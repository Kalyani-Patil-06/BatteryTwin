import 'dart:math' as math;

import '../data/greenhub_priors.dart';
import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import 'experiment_runner.dart';
import 'monte_carlo_engine.dart';

class CalibrationBinPoint {
  const CalibrationBinPoint({
    required this.binIndex,
    required this.meanPredicted,
    required this.observedRate,
    required this.count,
  });

  final int binIndex;
  final double meanPredicted;
  final double observedRate;
  final int count;
}

class BacktestReport {
  const BacktestReport({
    required this.missionCount,
    required this.twinBins,
    required this.twinBrier,
    required this.priorBrier,
    required this.movingAvgBrier,
    required this.measuredPoints,
  });

  final int missionCount;
  final List<CalibrationBinPoint> twinBins;
  final double twinBrier;
  final double priorBrier;
  final double movingAvgBrier;
  /// Real WP-4 run points plotted separately as (predictedSuccessProb, observed0or1).
  final List<(double predictedProb, double observedOutcome)> measuredPoints;
}

class BacktestRunner {
  const BacktestRunner._();

  static double computeBrierScore(List<(double prob, int outcome)> pairs) {
    if (pairs.isEmpty) return 0.0;
    var sum = 0.0;
    for (final (p, y) in pairs) {
      final diff = p.clamp(0.0, 1.0) - y;
      sum += diff * diff;
    }
    return sum / pairs.length;
  }

  static List<CalibrationBinPoint> buildCalibrationBins(
    List<(double prob, int outcome)> pairs, {
    int numBins = 10,
  }) {
    final buckets = List.generate(numBins, (_) => <(double, int)>[]);
    for (final pair in pairs) {
      final idx = (pair.$1.clamp(0.0, 0.9999) * numBins).floor();
      buckets[idx].add(pair);
    }

    final points = <CalibrationBinPoint>[];
    for (var i = 0; i < numBins; i++) {
      final list = buckets[i];
      if (list.isEmpty) continue;
      final meanP = list.map((e) => e.$1).reduce((a, b) => a + b) / list.length;
      final obs = list.map((e) => e.$2).reduce((a, b) => a + b) / list.length;
      points.add(
        CalibrationBinPoint(
          binIndex: i,
          meanPredicted: meanP,
          observedRate: obs,
          count: list.length,
        ),
      );
    }
    return points;
  }

  /// Generates randomized missions, forecasts P(success) at t=0, and simulates
  /// one true outcome per mission on a hidden perturbed device.
  static BacktestReport runBacktest({
    required PowerFingerprint calibratedFingerprint,
    double recentMeanPowerMw = 1950.0,
    List<ExperimentRunSummary> realRuns = const [],
    int missions = 160,
    int seed = 101,
  }) {
    final rng = math.Random(seed);
    final prior = GreenHubPriors.defaultPrior();

    // Hidden "true" device perturbs component weights by ±10% around calibrated twin
    final hiddenDevice = calibratedFingerprint.copyWith(
      screenMaxBrightnessMw:
          calibratedFingerprint.screenMaxBrightnessMw * (0.92 + rng.nextDouble() * 0.16),
      gpsHighFreqMw:
          calibratedFingerprint.gpsHighFreqMw * (0.90 + rng.nextDouble() * 0.20),
      video1080pMw:
          calibratedFingerprint.video1080pMw * (0.90 + rng.nextDouble() * 0.20),
      network5gMw:
          calibratedFingerprint.network5gMw * (0.90 + rng.nextDouble() * 0.20),
    );

    final twinPairs = <(double, int)>[];
    final priorPairs = <(double, int)>[];
    final maPairs = <(double, int)>[];

    final activities = [
      ActivityType.navigation,
      ActivityType.cameraStills,
      ActivityType.videoRecording,
      ActivityType.videoCall,
      ActivityType.musicStreaming,
    ];

    for (var i = 0; i < missions; i++) {
      final startSoc = 18.0 + rng.nextDouble() * 52.0;
      final chargerEta = 60 + rng.nextInt(100);
      final net = rng.nextBool() ? NetworkKind.cellular4g : NetworkKind.cellular5g;

      final seg1 = MissionSegment(
        activity: activities[rng.nextInt(activities.length)],
        durationMinutes: 20 + rng.nextInt(35),
        targetBrightness: 0.55 + rng.nextDouble() * 0.35,
      );
      final seg2 = MissionSegment(
        activity: activities[rng.nextInt(activities.length)],
        durationMinutes: 15 + rng.nextInt(35),
        targetBrightness: 0.55 + rng.nextDouble() * 0.35,
      );

      final contract = MissionContract(
        id: 'bt_$i',
        title: 'Backtest $i',
        segments: [seg1, seg2],
        chargerAvailableAtMinute: chargerEta,
        requiredEndSocPercent: 5.0,
      );

      // 1. Calibrated Twin forecast
      final twinForecast = MonteCarloEngine.simulate(
        startingSoc: startSoc,
        contract: contract,
        fingerprint: calibratedFingerprint,
        networkType: net,
        ambientTempC: 32.0,
        usedHardwareCurrent: true,
        policyMode: PolicyMode.unmanaged,
        rollouts: 90,
        stepMinutes: 4,
        seed: seed + i,
      );

      // 2. Uncalibrated Prior forecast
      final priorForecast = MonteCarloEngine.simulate(
        startingSoc: startSoc,
        contract: contract,
        fingerprint: prior,
        networkType: net,
        ambientTempC: 32.0,
        usedHardwareCurrent: true,
        policyMode: PolicyMode.unmanaged,
        rollouts: 70,
        stepMinutes: 4,
        seed: seed + 1000 + i,
      );

      // 3. Naive Moving Average rule: project constant recentMeanPowerMw over horizon
      //    and map (projectedEndSoc - reserve) through logistic scale = 6.0%.
      final energyWh = calibratedFingerprint.totalEnergyWh;
      final estUsedSoc =
          ((recentMeanPowerMw / 1000.0) * (chargerEta / 60.0) / energyWh) * 100.0;
      final margin = (startSoc - estUsedSoc) - contract.requiredEndSocPercent;
      final maProb = 1.0 / (1.0 + math.exp(-margin / 6.0));

      // Ground-truth single rollout on hidden perturbed device
      final truth = MonteCarloEngine.simulate(
        startingSoc: startSoc,
        contract: contract,
        fingerprint: hiddenDevice,
        networkType: net,
        ambientTempC: 32.0,
        usedHardwareCurrent: true,
        policyMode: PolicyMode.unmanaged,
        rollouts: 1,
        stepMinutes: 4,
        seed: seed + 5000 + i,
      );
      final outcome = truth.successProbability >= 0.5 ? 1 : 0;

      twinPairs.add((twinForecast.successProbability, outcome));
      priorPairs.add((priorForecast.successProbability, outcome));
      maPairs.add((maProb, outcome));
    }

    final measuredPoints = realRuns.map((r) {
      final p = (1.0 / (1.0 + math.exp(-(r.predictedEndSoc - 5.0) / 4.0)))
          .clamp(0.0, 1.0);
      final y = r.endSoc >= 5 ? 1.0 : 0.0;
      return (p, y);
    }).toList();

    return BacktestReport(
      missionCount: missions,
      twinBins: buildCalibrationBins(twinPairs),
      twinBrier: computeBrierScore(twinPairs),
      priorBrier: computeBrierScore(priorPairs),
      movingAvgBrier: computeBrierScore(maPairs),
      measuredPoints: measuredPoints,
    );
  }
}
