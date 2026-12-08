import 'dart:isolate';
import 'dart:math' as math;

import '../models/forecast_result.dart';
import '../models/lever_action.dart';
import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import 'charging_predictor.dart';
import 'power_model.dart';

enum PolicyMode {
  unmanaged,
  conventional20Saver,
  smartReactive,
  batteryTwinMpc,
}

class EngineConfig {
  const EngineConfig({
    this.useCalibration = true,
    this.useDriftReplan = true,
    this.useKalman = true,
    this.useInteractionPenalty = true,
  });

  final bool useCalibration;
  final bool useDriftReplan;
  final bool useKalman;
  final bool useInteractionPenalty;
}

class MonteCarloEngine {
  const MonteCarloEngine._();

  static Future<ForecastResult> simulateAsync({
    required double startingSoc,
    required MissionContract contract,
    required PowerFingerprint fingerprint,
    required NetworkKind networkType,
    required double ambientTempC,
    required bool usedHardwareCurrent,
    PolicyMode policyMode = PolicyMode.batteryTwinMpc,
    List<LeverAction> appliedLevers = const [],
    int rollouts = 1000,
    int stepMinutes = 2,
    int seed = 42,
    double extraDriftMultiplier = 1.0,
    EngineConfig config = const EngineConfig(),
    ChargingOpportunityDistribution? chargerDistribution,
  }) {
    return Isolate.run(
      () => simulate(
        startingSoc: startingSoc,
        contract: contract,
        fingerprint: fingerprint,
        networkType: networkType,
        ambientTempC: ambientTempC,
        usedHardwareCurrent: usedHardwareCurrent,
        policyMode: policyMode,
        appliedLevers: appliedLevers,
        rollouts: rollouts,
        stepMinutes: stepMinutes,
        seed: seed,
        extraDriftMultiplier: extraDriftMultiplier,
        config: config,
        chargerDistribution: chargerDistribution,
      ),
    );
  }

  static ForecastResult simulate({
    required double startingSoc,
    required MissionContract contract,
    required PowerFingerprint fingerprint,
    required NetworkKind networkType,
    required double ambientTempC,
    required bool usedHardwareCurrent,
    PolicyMode policyMode = PolicyMode.batteryTwinMpc,
    List<LeverAction> appliedLevers = const [],
    int rollouts = 1000,
    int stepMinutes = 2,
    int seed = 42,
    double extraDriftMultiplier = 1.0,
    EngineConfig config = const EngineConfig(),
    ChargingOpportunityDistribution? chargerDistribution,
  }) {
    final rng = math.Random(seed);
    final totalMinutes = contract.totalHorizonMinutes;
    final numSteps = math.max(1, (totalMinutes / stepMinutes).ceil());

    // Build per-minute baseline workload schedule from MissionContract
    final stepWorkloads = _expandContractToSteps(
      contract: contract,
      numSteps: numSteps,
      stepMinutes: stepMinutes,
      networkType: networkType,
      ambientTempC: ambientTempC,
    );

    final socMatrix = List.generate(
      numSteps + 1,
      (_) => List<double>.filled(rollouts, 0.0),
    );
    final endSocs = List<double>.filled(rollouts, 0.0);
    final cutoffMinutes = List<double>.filled(rollouts, totalMinutes.toDouble());
    var successCount = 0;
    var shutdownCount = 0;
    var totalEnergyWhAcc = 0.0;

    // Noise standard deviation widens when hardware current sensor is unavailable
    // or Kalman smoothing is disabled.
    final noiseStdRatio =
        (usedHardwareCurrent ? 0.11 : 0.19) + (config.useKalman ? 0.0 : 0.045);
    const arPhi = 0.72;
    final innovationScale = math.sqrt(1.0 - arPhi * arPhi);

    final packEnergyWh = math.max(5.0, fingerprint.totalEnergyWh);

    for (var r = 0; r < rollouts; r++) {
      var soc = startingSoc.clamp(0.0, 100.0);
      var temp = ambientTempC;
      var arNoise = 0.0;
      var survived = true;
      var shutdownAt = totalMinutes.toDouble();
      var rolloutWh = 0.0;
      final recentMwWindow = <double>[];
      var smartSaverEngaged = false;

      // WP-7: If learned charger distribution is supplied, sample charger arrival
      final rolloutChargerMin = (chargerDistribution != null &&
              chargerDistribution.hasSufficientHistory)
          ? chargerDistribution.sampleChargerMinute(rng)
          : totalMinutes;

      socMatrix[0][r] = soc;

      for (var s = 0; s < numSteps; s++) {
        final currentMin = (s + 1) * stepMinutes;
        if (!survived) {
          socMatrix[s + 1][r] = 0.0;
          continue;
        }

        var workload = stepWorkloads[s].copyWith(temperatureC: temp);

        if (policyMode == PolicyMode.conventional20Saver && soc <= 20.0) {
          // Conventional OS Battery Saver only reacts at <=20%: cuts background sync & dims slightly
          workload = workload.copyWith(
            brightness: math.min(workload.brightness, 0.55),
            syncDeferred: true,
            analyticsThrottled: true,
          );
        } else if (policyMode == PolicyMode.smartReactive) {
          if (smartSaverEngaged) {
            workload = workload.copyWith(
              brightness: math.min(workload.brightness, 0.50),
              gpsHighAccuracy: false,
              syncDeferred: true,
              analyticsThrottled: true,
            );
          }
        } else if (policyMode == PolicyMode.batteryTwinMpc) {
          final activeSet = config.useDriftReplan
              ? appliedLevers
              : appliedLevers.take(1).toList();
          workload =
              applyLeversToWorkload(workload, activeSet, contract.constraints);
        }

        final meanMw = PowerModel.predictPowerMw(
              fingerprint,
              workload,
              useInteractionPenalty: config.useInteractionPenalty,
            ) *
            extraDriftMultiplier;

        // AR(1) temporally correlated stochastic perturbation
        final z = _gaussian(rng);
        arNoise = arPhi * arNoise + innovationScale * z;
        final noisyMw =
            (meanMw * (1.0 + noiseStdRatio * arNoise)).clamp(60.0, 14000.0);

        if (policyMode == PolicyMode.smartReactive) {
          recentMwWindow.add(noisyMw);
          if (recentMwWindow.length > 5) recentMwWindow.removeAt(0);
          final maMw =
              recentMwWindow.reduce((a, b) => a + b) / recentMwWindow.length;
          final remainingWh = (soc / 100.0) * packEnergyWh;
          final estTteMinutes = (remainingWh / (maMw / 1000.0)) * 60.0;
          final timeToCharger = math.max(0, totalMinutes - currentMin);
          if (estTteMinutes < timeToCharger + 15.0) {
            smartSaverEngaged = true;
          }
        }

        final stepWh = (noisyMw / 1000.0) * (stepMinutes / 60.0);
        rolloutWh += stepWh;
        final deltaSoc = (stepWh / packEnergyWh) * 100.0;
        soc = math.max(0.0, soc - deltaSoc);

        // Simple thermal drift model: heavy loads warm up, idle cools down
        final heatInput = (noisyMw - 1400.0) / 3500.0;
        temp = (temp + heatInput * (stepMinutes * 0.14) - (temp - ambientTempC) * 0.05)
            .clamp(20.0, 48.0);

        // Terminal voltage sag shutdown cutoff (>0% under heavy load or high heat)
        final dynamicCutoff = fingerprint.shutdownCutoffSoc +
            (noisyMw > 3000.0 ? 1.5 : 0.0) +
            (temp > 40.0 ? 1.0 : 0.0);

        if (soc <= dynamicCutoff) {
          survived = false;
          shutdownCount++;
          shutdownAt = currentMin.toDouble();
          soc = 0.0;
        }

        socMatrix[s + 1][r] = soc;

        if (rolloutChargerMin <= currentMin &&
            survived &&
            soc >= contract.requiredEndSocPercent) {
          // Reached sampled charger early — hold SOC at charger arrival for survival check
          for (var rem = s + 1; rem < numSteps; rem++) {
            socMatrix[rem + 1][r] = soc;
          }
          break;
        }
      }

      if (survived && soc >= contract.requiredEndSocPercent) {
        successCount++;
      }

      endSocs[r] = soc;
      cutoffMinutes[r] = shutdownAt;
      totalEnergyWhAcc += rolloutWh;
    }

    final timeline = <TimeSeriesPoint>[];
    for (var s = 0; s <= numSteps; s++) {
      final col = List<double>.from(socMatrix[s])..sort();
      timeline.add(
        TimeSeriesPoint(
          minute: math.min(s * stepMinutes, totalMinutes),
          p10: _percentile(col, 0.10),
          p50: _percentile(col, 0.50),
          p90: _percentile(col, 0.90),
        ),
      );
    }

    endSocs.sort();
    cutoffMinutes.sort();

    final label = switch (policyMode) {
      PolicyMode.unmanaged => 'Unmanaged',
      PolicyMode.conventional20Saver => 'Conventional 20% Saver',
      PolicyMode.smartReactive => 'Smart Reactive',
      PolicyMode.batteryTwinMpc => 'BatteryTwin MPC',
    };

    final comfortPenalty = appliedLevers.fold<double>(
      0.0,
      (sum, l) => sum + l.comfortCost * 3.2,
    );
    final comfortScore = switch (policyMode) {
      PolicyMode.conventional20Saver => 86.0,
      PolicyMode.smartReactive => 80.0,
      _ => (100.0 - comfortPenalty).clamp(40.0, 100.0),
    };

    return ForecastResult(
      timeline: timeline,
      successProbability: successCount / rollouts,
      medianEndSoc: _percentile(endSocs, 0.50),
      p10EndSoc: _percentile(endSocs, 0.10),
      p90EndSoc: _percentile(endSocs, 0.90),
      medianTimeToCutoffMinutes: _percentile(cutoffMinutes, 0.50),
      expectedTotalEnergyWh: totalEnergyWhAcc / rollouts,
      shutdownEventsCount: shutdownCount,
      totalRollouts: rollouts,
      usedHardwareCurrent: usedHardwareCurrent,
      policyLabel: label,
      comfortScore: comfortScore,
    );
  }

  static ActiveWorkloadState applyLeversToWorkload(
    ActiveWorkloadState state,
    List<LeverAction> levers,
    ComfortConstraint constraints,
  ) {
    var updated = state;
    for (final lever in levers) {
      switch (lever.type) {
        case LeverType.deferBackgroundSync:
          updated = updated.copyWith(syncDeferred: true);
        case LeverType.throttleAnalytics:
          updated = updated.copyWith(analyticsThrottled: true);
        case LeverType.relaxGpsInterval:
          if (updated.gpsActive) {
            updated = updated.copyWith(gpsHighAccuracy: false);
          }
        case LeverType.dimScreen:
          if (updated.screenOn) {
            final target = math.max(constraints.minBrightness, 0.45);
            updated = updated.copyWith(
              brightness: math.min(updated.brightness, target),
            );
          }
        case LeverType.pauseCameraPreview:
          if (updated.cameraActive && !updated.videoRecording) {
            updated = updated.copyWith(cameraPreviewPaused: true);
          }
        case LeverType.adaptiveMapDim:
          if (updated.gpsActive && updated.screenOn && !updated.cameraActive) {
            final target = math.max(constraints.minBrightness, 0.35);
            updated = updated.copyWith(
              brightness: math.min(updated.brightness, target),
            );
          }
        case LeverType.capVideo720p:
          if (updated.videoRecording &&
              constraints.minVideoResolution == VideoResolutionPreset.p720) {
            updated = updated.copyWith(
              videoResolution: VideoResolutionPreset.p720,
            );
          }
        case LeverType.advisorySwitch4g:
          if (updated.networkType == NetworkKind.cellular5g) {
            updated = updated.copyWith(networkType: NetworkKind.cellular4g);
          }
        case LeverType.advisorySystemSaver:
          updated = updated.copyWith(
            syncDeferred: true,
            analyticsThrottled: true,
          );
      }
    }
    return updated;
  }

  static List<ActiveWorkloadState> _expandContractToSteps({
    required MissionContract contract,
    required int numSteps,
    required int stepMinutes,
    required NetworkKind networkType,
    required double ambientTempC,
  }) {
    final result = <ActiveWorkloadState>[];
    for (var s = 0; s < numSteps; s++) {
      final minute = s * stepMinutes;
      var cursor = 0;
      MissionSegment? matched;
      for (final seg in contract.segments) {
        if (minute >= cursor && minute < cursor + seg.durationMinutes) {
          matched = seg;
          break;
        }
        cursor += seg.durationMinutes;
      }

      if (matched != null) {
        result.add(
          ActiveWorkloadState.fromSegment(
            matched,
            networkType: networkType,
            temperatureC: ambientTempC,
          ),
        );
      } else {
        // Remaining time until charger arrives is standby
        result.add(
          ActiveWorkloadState.fromSegment(
            const MissionSegment(
              activity: ActivityType.idleStandby,
              durationMinutes: 1,
            ),
            networkType: networkType,
            temperatureC: ambientTempC,
          ),
        );
      }
    }
    return result;
  }

  static double _gaussian(math.Random rng) {
    final u1 = math.max(1e-7, rng.nextDouble());
    final u2 = rng.nextDouble();
    return math.sqrt(-2.0 * math.log(u1)) * math.cos(2.0 * math.pi * u2);
  }

  static double _percentile(List<double> sorted, double q) {
    if (sorted.isEmpty) return 0.0;
    final idx = (q * (sorted.length - 1)).clamp(0.0, (sorted.length - 1).toDouble());
    final lo = idx.floor();
    final hi = idx.ceil();
    if (lo == hi) return sorted[lo];
    final frac = idx - lo;
    return sorted[lo] * (1.0 - frac) + sorted[hi] * frac;
  }
}
