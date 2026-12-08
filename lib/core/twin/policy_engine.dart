import '../models/forecast_result.dart';
import '../models/lever_action.dart';
import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import 'charging_predictor.dart';
import 'monte_carlo_engine.dart';

class PolicyPlan {
  const PolicyPlan({
    required this.baselineForecast,
    required this.optimizedForecast,
    required this.selectedLevers,
    required this.advisoryLevers,
    required this.totalMinutesGained,
  });

  final ForecastResult baselineForecast;
  final ForecastResult optimizedForecast;
  final List<LeverAction> selectedLevers;
  final List<LeverAction> advisoryLevers;
  final double totalMinutesGained;
}

class DriftAssessment {
  const DriftAssessment({
    required this.isDrifting,
    required this.driftRatioPct,
    required this.message,
  });

  final bool isDrifting;
  final double driftRatioPct;
  final String message;
}

class PolicyEngine {
  const PolicyEngine._();

  static List<LeverAction> buildCandidateLevers(
    MissionContract contract,
    NetworkKind networkType,
  ) {
    final c = contract.constraints;
    final candidates = <LeverAction>[];

    if (c.allowSyncDeferral) {
      candidates.add(
        const LeverAction(
          type: LeverType.deferBackgroundSync,
          title: 'Defer Non-Critical Sync',
          description: 'Batch cloud backups & uploads until charger arrives.',
          tier: ComfortTier.l1Subtle,
          comfortCost: 0.8,
          isAutomatedInRunner: true,
          estimatedPowerSavedMw: 165.0,
        ),
      );
    }

    candidates.add(
      const LeverAction(
        type: LeverType.throttleAnalytics,
        title: 'Throttle Background Telemetry',
        description: 'Pause non-essential polling & heavy UI animations.',
        tier: ComfortTier.l1Subtle,
        comfortCost: 1.0,
        isAutomatedInRunner: true,
        estimatedPowerSavedMw: 120.0,
      ),
    );

    if (c.allowGpsRelaxation) {
      candidates.add(
        const LeverAction(
          type: LeverType.relaxGpsInterval,
          title: 'Adaptive GPS Cadence (5s / 25m)',
          description: 'Switch geolocator from 1Hz polling to distance-filtered.',
          tier: ComfortTier.l1Subtle,
          comfortCost: 1.4,
          isAutomatedInRunner: true,
          estimatedPowerSavedMw: 265.0,
        ),
      );
    }

    if (c.allowPreviewPause) {
      candidates.add(
        const LeverAction(
          type: LeverType.pauseCameraPreview,
          title: 'Pause Camera Viewfinder Idle',
          description: 'Keep sensor warm but pause viewfinder between shots.',
          tier: ComfortTier.l2Moderate,
          comfortCost: 2.0,
          isAutomatedInRunner: true,
          estimatedPowerSavedMw: 380.0,
        ),
      );
    }

    candidates.add(
      LeverAction(
        type: LeverType.dimScreen,
        title: 'Smart Display Cap (${(c.minBrightness * 100).round()}–45%)',
        description: 'Clamp in-app brightness while preserving readability.',
        tier: ComfortTier.l2Moderate,
        comfortCost: 2.6,
        isAutomatedInRunner: true,
        estimatedPowerSavedMw: 490.0,
      ),
    );

    if (c.allowAutoDimWhenStationary) {
      candidates.add(
        const LeverAction(
          type: LeverType.adaptiveMapDim,
          title: 'Dim Map When Stationary',
          description: 'Drop navigation display brightness at red lights/stops.',
          tier: ComfortTier.l2Moderate,
          comfortCost: 2.2,
          isAutomatedInRunner: true,
          estimatedPowerSavedMw: 320.0,
        ),
      );
    }

    if (c.minVideoResolution == VideoResolutionPreset.p720) {
      candidates.add(
        const LeverAction(
          type: LeverType.capVideo720p,
          title: 'Cap Video Recording to 720p',
          description: 'Step down from 1080p/4K within your comfort floor.',
          tier: ComfortTier.l3Strong,
          comfortCost: 4.0,
          isAutomatedInRunner: true,
          estimatedPowerSavedMw: 600.0,
        ),
      );
    }

    // Advisory cards (OS-restricted controls the user can tap to open settings)
    if (networkType == NetworkKind.cellular5g) {
      candidates.add(
        const LeverAction(
          type: LeverType.advisorySwitch4g,
          title: 'Advisory: Prefer 4G LTE over 5G',
          description: 'Android restricts automatic radio switching; open Mobile Network settings.',
          tier: ComfortTier.l2Moderate,
          comfortCost: 2.4,
          isAutomatedInRunner: false,
          estimatedPowerSavedMw: 410.0,
        ),
      );
    }

    candidates.add(
      const LeverAction(
        type: LeverType.advisorySystemSaver,
        title: 'Advisory: Enable System Battery Saver',
        description: 'OS reserves system Battery Saver for user toggle; tap to open Battery settings.',
        tier: ComfortTier.l4Survival,
        comfortCost: 5.5,
        isAutomatedInRunner: false,
        estimatedPowerSavedMw: 350.0,
      ),
    );

    return candidates;
  }

  /// Greedily selects the lowest-comfort-cost automated levers until P(success) reaches target.
  static PolicyPlan planMission({
    required double startingSoc,
    required MissionContract contract,
    required PowerFingerprint fingerprint,
    required NetworkKind networkType,
    required double ambientTempC,
    required bool usedHardwareCurrent,
    double extraDriftMultiplier = 1.0,
    int fullRollouts = 1000,
    EngineConfig config = const EngineConfig(),
    ChargingOpportunityDistribution? chargerDistribution,
  }) {
    final baseline = MonteCarloEngine.simulate(
      startingSoc: startingSoc,
      contract: contract,
      fingerprint: fingerprint,
      networkType: networkType,
      ambientTempC: ambientTempC,
      usedHardwareCurrent: usedHardwareCurrent,
      policyMode: PolicyMode.unmanaged,
      rollouts: fullRollouts,
      extraDriftMultiplier: extraDriftMultiplier,
      config: config,
      chargerDistribution: chargerDistribution,
    );

    final allCandidates = buildCandidateLevers(contract, networkType);
    final automated = allCandidates.where((l) => l.isAutomatedInRunner).toList();
    final advisories = allCandidates.where((l) => !l.isAutomatedInRunner).toList();

    // Score each candidate marginally for waterfall ranking
    final scored = <LeverAction>[];
    for (final lever in automated) {
      final probe = MonteCarloEngine.simulate(
        startingSoc: startingSoc,
        contract: contract,
        fingerprint: fingerprint,
        networkType: networkType,
        ambientTempC: ambientTempC,
        usedHardwareCurrent: usedHardwareCurrent,
        policyMode: PolicyMode.batteryTwinMpc,
        appliedLevers: [lever],
        rollouts: 240,
        extraDriftMultiplier: extraDriftMultiplier,
        config: config,
        chargerDistribution: chargerDistribution,
      );
      final minsGained =
          (probe.medianTimeToCutoffMinutes - baseline.medianTimeToCutoffMinutes)
              .clamp(0.0, 120.0);
      // Fallback analytic minutes gain if both already survive past cutoff
      final analyticGain = (lever.estimatedPowerSavedMw / 2400.0) * 18.0;
      final effectiveGain = minsGained > 0.5 ? minsGained : analyticGain;
      final probDelta = probe.successProbability - baseline.successProbability;

      scored.add(
        lever.copyWith(
          minutesGained: effectiveGain,
          probabilityDelta: probDelta,
        ),
      );
    }

    // Sort by minutes gained per unit of comfort lost (descending)
    scored.sort((a, b) => b.efficiencyScore.compareTo(a.efficiencyScore));

    final selected = <LeverAction>[];
    var currentForecast = baseline;

    if (baseline.successProbability < contract.targetSuccessProbability) {
      for (final lever in scored) {
        final nextSet = [...selected, lever.copyWith(isApplied: true)];
        final nextForecast = MonteCarloEngine.simulate(
          startingSoc: startingSoc,
          contract: contract,
          fingerprint: fingerprint,
          networkType: networkType,
          ambientTempC: ambientTempC,
          usedHardwareCurrent: usedHardwareCurrent,
          policyMode: PolicyMode.batteryTwinMpc,
          appliedLevers: nextSet,
          rollouts: 300,
          extraDriftMultiplier: extraDriftMultiplier,
          config: config,
          chargerDistribution: chargerDistribution,
        );

        final marginalProb =
            nextForecast.successProbability - currentForecast.successProbability;
        final marginalMins = nextForecast.medianTimeToCutoffMinutes -
            currentForecast.medianTimeToCutoffMinutes;

        selected.add(
          lever.copyWith(
            isApplied: true,
            minutesGained: marginalMins > 0.4 ? marginalMins : lever.minutesGained,
            probabilityDelta: marginalProb,
          ),
        );
        currentForecast = nextForecast;

        if (currentForecast.successProbability >=
            contract.targetSuccessProbability) {
          break;
        }
      }
    }

    // Final high-precision 1,000-rollout forecast with selected levers
    final finalOptimized = selected.isEmpty
        ? baseline
        : MonteCarloEngine.simulate(
            startingSoc: startingSoc,
            contract: contract,
            fingerprint: fingerprint,
            networkType: networkType,
            ambientTempC: ambientTempC,
            usedHardwareCurrent: usedHardwareCurrent,
            policyMode: PolicyMode.batteryTwinMpc,
            appliedLevers: selected,
            rollouts: fullRollouts,
            extraDriftMultiplier: extraDriftMultiplier,
            config: config,
            chargerDistribution: chargerDistribution,
          );

    // Also annotate advisories with estimated potential gains
    final annotatedAdvisories = advisories
        .map(
          (adv) => adv.copyWith(
            minutesGained: (adv.estimatedPowerSavedMw / 2400.0) * 18.0,
          ),
        )
        .toList();

    final totalGain = selected.fold<double>(
      0.0,
      (sum, l) => sum + l.minutesGained,
    );

    return PolicyPlan(
      baselineForecast: baseline,
      optimizedForecast: finalOptimized,
      selectedLevers: selected,
      advisoryLevers: annotatedAdvisories,
      totalMinutesGained: totalGain,
    );
  }

  /// Closed-loop MPC check: compares observed power draw against predicted draw.
  static DriftAssessment assessLiveDrift({
    required double predictedPowerMw,
    required double observedPowerMw,
  }) {
    if (predictedPowerMw <= 100.0 || observedPowerMw <= 100.0) {
      return const DriftAssessment(
        isDrifting: false,
        driftRatioPct: 0.0,
        message: 'Tracking within forecast band.',
      );
    }

    final ratioPct = ((observedPowerMw - predictedPowerMw) / predictedPowerMw) * 100.0;
    if (ratioPct >= 14.0) {
      return DriftAssessment(
        isDrifting: true,
        driftRatioPct: ratioPct,
        message:
            'Drain +${ratioPct.toStringAsFixed(0)}% above twin forecast — re-planning & escalating levers.',
      );
    }

    return DriftAssessment(
      isDrifting: false,
      driftRatioPct: ratioPct,
      message: 'Real drain tracking within ${ratioPct.abs().toStringAsFixed(0)}% of twin.',
    );
  }
}
