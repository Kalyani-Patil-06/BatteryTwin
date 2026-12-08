import 'dart:math' as math;

import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';

class ActiveWorkloadState {
  const ActiveWorkloadState({
    required this.screenOn,
    required this.brightness,
    required this.cpuLoad,
    required this.gpsActive,
    required this.gpsHighAccuracy,
    required this.cameraActive,
    required this.cameraPreviewPaused,
    required this.videoRecording,
    required this.videoResolution,
    required this.networkType,
    required this.audioActive,
    required this.hotspotActive,
    required this.temperatureC,
    this.syncDeferred = false,
    this.analyticsThrottled = false,
    this.activeSyncTransfer = false,
  });

  final bool screenOn;
  final double brightness;
  final double cpuLoad;
  final bool gpsActive;
  final bool gpsHighAccuracy;
  final bool cameraActive;
  final bool cameraPreviewPaused;
  final bool videoRecording;
  final VideoResolutionPreset videoResolution;
  final NetworkKind networkType;
  final bool audioActive;
  final bool hotspotActive;
  final double temperatureC;
  final bool syncDeferred;
  final bool analyticsThrottled;
  final bool activeSyncTransfer;

  ActiveWorkloadState copyWith({
    bool? screenOn,
    double? brightness,
    double? cpuLoad,
    bool? gpsActive,
    bool? gpsHighAccuracy,
    bool? cameraActive,
    bool? cameraPreviewPaused,
    bool? videoRecording,
    VideoResolutionPreset? videoResolution,
    NetworkKind? networkType,
    bool? audioActive,
    bool? hotspotActive,
    double? temperatureC,
    bool? syncDeferred,
    bool? analyticsThrottled,
    bool? activeSyncTransfer,
  }) {
    return ActiveWorkloadState(
      screenOn: screenOn ?? this.screenOn,
      brightness: brightness ?? this.brightness,
      cpuLoad: cpuLoad ?? this.cpuLoad,
      gpsActive: gpsActive ?? this.gpsActive,
      gpsHighAccuracy: gpsHighAccuracy ?? this.gpsHighAccuracy,
      cameraActive: cameraActive ?? this.cameraActive,
      cameraPreviewPaused: cameraPreviewPaused ?? this.cameraPreviewPaused,
      videoRecording: videoRecording ?? this.videoRecording,
      videoResolution: videoResolution ?? this.videoResolution,
      networkType: networkType ?? this.networkType,
      audioActive: audioActive ?? this.audioActive,
      hotspotActive: hotspotActive ?? this.hotspotActive,
      temperatureC: temperatureC ?? this.temperatureC,
      syncDeferred: syncDeferred ?? this.syncDeferred,
      analyticsThrottled: analyticsThrottled ?? this.analyticsThrottled,
      activeSyncTransfer: activeSyncTransfer ?? this.activeSyncTransfer,
    );
  }

  factory ActiveWorkloadState.fromSegment(
    MissionSegment seg, {
    NetworkKind networkType = NetworkKind.cellular4g,
    double temperatureC = 32.0,
  }) {
    return switch (seg.activity) {
      ActivityType.navigation => ActiveWorkloadState(
          screenOn: true,
          brightness: seg.targetBrightness,
          cpuLoad: 0.46,
          gpsActive: true,
          gpsHighAccuracy: seg.gpsHighAccuracy,
          cameraActive: false,
          cameraPreviewPaused: false,
          videoRecording: false,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: false,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
      ActivityType.cameraStills => ActiveWorkloadState(
          screenOn: true,
          brightness: seg.targetBrightness,
          cpuLoad: 0.56,
          gpsActive: seg.gpsHighAccuracy,
          gpsHighAccuracy: false,
          cameraActive: true,
          cameraPreviewPaused: false,
          videoRecording: false,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: false,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
      ActivityType.videoRecording => ActiveWorkloadState(
          screenOn: true,
          brightness: seg.targetBrightness,
          cpuLoad: 0.72,
          gpsActive: false,
          gpsHighAccuracy: false,
          cameraActive: true,
          cameraPreviewPaused: false,
          videoRecording: true,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: false,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
      ActivityType.videoCall => ActiveWorkloadState(
          screenOn: true,
          brightness: seg.targetBrightness,
          cpuLoad: 0.68,
          gpsActive: false,
          gpsHighAccuracy: false,
          cameraActive: true,
          cameraPreviewPaused: false,
          videoRecording: true,
          videoResolution: VideoResolutionPreset.p720,
          networkType: networkType,
          audioActive: true,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
      ActivityType.musicStreaming => ActiveWorkloadState(
          screenOn: false,
          brightness: 0.0,
          cpuLoad: 0.16,
          gpsActive: false,
          gpsHighAccuracy: false,
          cameraActive: false,
          cameraPreviewPaused: false,
          videoRecording: false,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: true,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
      ActivityType.hotspot => ActiveWorkloadState(
          screenOn: false,
          brightness: 0.0,
          cpuLoad: 0.22,
          gpsActive: false,
          gpsHighAccuracy: false,
          cameraActive: false,
          cameraPreviewPaused: false,
          videoRecording: false,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: false,
          hotspotActive: true,
          temperatureC: temperatureC,
        ),
      ActivityType.idleStandby => ActiveWorkloadState(
          screenOn: false,
          brightness: 0.0,
          cpuLoad: 0.06,
          gpsActive: false,
          gpsHighAccuracy: false,
          cameraActive: false,
          cameraPreviewPaused: false,
          videoRecording: false,
          videoResolution: seg.videoResolution,
          networkType: networkType,
          audioActive: false,
          hotspotActive: false,
          temperatureC: temperatureC,
        ),
    };
  }
}

/// Hybrid Physics + Online Regularized Residual Power Model.
class PowerModel {
  const PowerModel._();

  /// Predicts total power draw (mW) from physics component terms + interaction residual.
  static double predictPowerMw(
    PowerFingerprint fp,
    ActiveWorkloadState state, {
    bool useInteractionPenalty = true,
  }) {
    var total = fp.baselineIdleMw;

    if (state.screenOn) {
      // OLED/LCD brightness follows slightly super-linear gamma ~1.35
      final brightFactor = math.pow(state.brightness.clamp(0.05, 1.0), 1.35);
      total += fp.screenBaseMw + fp.screenMaxBrightnessMw * brightFactor;
    }

    final effectiveCpu = state.analyticsThrottled
        ? (state.cpuLoad * 0.85)
        : state.cpuLoad;
    total += fp.cpuActiveMw * effectiveCpu.clamp(0.0, 1.0);

    if (state.gpsActive) {
      total += state.gpsHighAccuracy ? fp.gpsHighFreqMw : fp.gpsRelaxedMw;
    }

    if (state.cameraActive) {
      if (state.videoRecording) {
        total += switch (state.videoResolution) {
          VideoResolutionPreset.p720 => fp.video720pMw,
          VideoResolutionPreset.p1080 => fp.video1080pMw,
          VideoResolutionPreset.p4k => fp.video4kMw,
        };
      } else if (!state.cameraPreviewPaused) {
        total += fp.cameraPreviewMw;
      } else {
        total += fp.cameraPreviewMw * 0.25;
      }
    }

    var netPower = switch (state.networkType) {
      NetworkKind.wifi => fp.networkWifiMw,
      NetworkKind.cellular4g => fp.network4gMw,
      NetworkKind.cellular5g => fp.network5gMw,
      NetworkKind.offline => 0.0,
    };
    if (state.activeSyncTransfer && state.networkType != NetworkKind.offline) {
      // Active HTTPS payload transfer elevates radio tail & RF power
      netPower *= 1.45;
    } else if (state.syncDeferred && state.networkType != NetworkKind.offline) {
      netPower *= 0.72;
    }
    total += netPower;

    if (state.audioActive) {
      total += fp.audioPlaybackMw;
    }
    if (state.hotspotActive) {
      total += fp.hotspotMw;
    }

    // Non-linear interaction residual: GPS + 5G + bright screen causes modem/display co-heating
    if (useInteractionPenalty &&
        state.gpsActive &&
        state.networkType == NetworkKind.cellular5g &&
        state.screenOn &&
        state.brightness >= 0.70) {
      total += fp.interactionNav5gBrightMw;
    }

    // Thermal resistance & throttling penalty above 35°C
    if (state.temperatureC > 35.0) {
      total += (state.temperatureC - 35.0) * fp.thermalSlopePerDegC;
    }

    return total.clamp(80.0, 12000.0);
  }

  static double predictSampleMw(
    PowerFingerprint fp,
    TelemetrySample sample, {
    bool useInteractionPenalty = true,
  }) {
    return predictPowerMw(
      fp,
      ActiveWorkloadState(
        screenOn: sample.isScreenOn,
        brightness: sample.screenBrightness,
        cpuLoad: sample.cpuLoadEstimate,
        gpsActive: sample.isGpsActive,
        gpsHighAccuracy: sample.isGpsActive,
        cameraActive: sample.isCameraActive,
        cameraPreviewPaused: false,
        videoRecording: sample.isCameraActive && sample.cpuLoadEstimate > 0.65,
        videoResolution: VideoResolutionPreset.p1080,
        networkType: sample.networkType,
        audioActive: false,
        hotspotActive: false,
        temperatureC: sample.temperatureC,
      ),
      useInteractionPenalty: useInteractionPenalty,
    );
  }

  /// Online regularized stochastic gradient / LMS calibration against observed watts.
  /// Learns the user's actual device coefficients within minutes while preserving bounds.
  static PowerFingerprint calibrateStep({
    required PowerFingerprint current,
    required TelemetrySample sample,
    double learningRate = 0.08,
    double l2Decay = 0.002,
  }) {
    if (sample.isCharging || sample.filteredPowerMw <= 50.0) {
      return current;
    }

    final predicted = predictSampleMw(current, sample);
    final observed = sample.filteredPowerMw;
    final error = (observed - predicted).clamp(-1800.0, 1800.0);
    final errRatio = (error / math.max(observed, 200.0)).clamp(-0.35, 0.35);

    // Update active component coefficients proportionally (regularized toward reasonable bounds)
    var baseline = current.baselineIdleMw;
    var screenMax = current.screenMaxBrightnessMw;
    var cpu = current.cpuActiveMw;
    var gpsHigh = current.gpsHighFreqMw;
    var camPrev = current.cameraPreviewMw;
    var net5g = current.network5gMw;
    var net4g = current.network4gMw;
    var interaction = current.interactionNav5gBrightMw;

    if (!sample.isScreenOn && !sample.isGpsActive && !sample.isCameraActive) {
      baseline = (baseline + learningRate * error - l2Decay * (baseline - 145))
          .clamp(60.0, 450.0);
    }

    if (sample.isScreenOn && sample.screenBrightness > 0.2) {
      final share = (current.screenMaxBrightnessMw * sample.screenBrightness) /
          math.max(predicted, 200.0);
      screenMax = (screenMax + learningRate * error * share * 1.4)
          .clamp(350.0, 2200.0);
    }

    if (sample.cpuLoadEstimate > 0.15) {
      cpu = (cpu + learningRate * error * 0.25).clamp(300.0, 2200.0);
    }

    if (sample.isGpsActive) {
      gpsHigh = (gpsHigh + learningRate * error * 0.28).clamp(180.0, 950.0);
    }

    if (sample.isCameraActive) {
      camPrev = (camPrev + learningRate * error * 0.38).clamp(550.0, 2600.0);
    }

    if (sample.networkType == NetworkKind.cellular5g) {
      net5g = (net5g + learningRate * error * 0.30).clamp(400.0, 1900.0);
    } else if (sample.networkType == NetworkKind.cellular4g) {
      net4g = (net4g + learningRate * error * 0.22).clamp(200.0, 1100.0);
    }

    if (sample.isGpsActive &&
        sample.networkType == NetworkKind.cellular5g &&
        sample.screenBrightness >= 0.70) {
      interaction =
          (interaction + learningRate * error * 0.20).clamp(50.0, 750.0);
    }

    final n = current.calibrationSamples + 1;
    final instantaneousMaePct = (errRatio.abs() * 100.0);
    final updatedPostMae = n == 1
        ? instantaneousMaePct
        : (current.postCalibrationMaePct * 0.85 + instantaneousMaePct * 0.15);

    return current.copyWith(
      baselineIdleMw: baseline,
      screenMaxBrightnessMw: screenMax,
      cpuActiveMw: cpu,
      gpsHighFreqMw: gpsHigh,
      cameraPreviewMw: camPrev,
      network4gMw: net4g,
      network5gMw: net5g,
      interactionNav5gBrightMw: interaction,
      calibrationSamples: n,
      postCalibrationMaePct: updatedPostMae,
      sourceLabel: n >= 5 ? 'Device Calibrated ($n samples)' : 'Calibrating...',
      lastCalibratedAt: sample.timestamp,
    );
  }
}
