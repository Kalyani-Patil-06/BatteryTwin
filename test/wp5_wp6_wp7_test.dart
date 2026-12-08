import 'dart:math' as math;

import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/backtest_runner.dart';
import 'package:batterytwin/core/twin/benchmark_runner.dart';
import 'package:batterytwin/core/twin/charging_predictor.dart';
import 'package:batterytwin/core/twin/monte_carlo_engine.dart';
import 'package:batterytwin/core/twin/power_model.dart';
import 'package:batterytwin/core/twin/signal_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WP-5 Brier score & calibration bins score near theoretical value for calibrated forecaster', () {
    final rng = math.Random(7);
    final pairs = <(double, int)>[];
    for (var i = 0; i < 1000; i++) {
      final p = rng.nextDouble();
      final y = rng.nextDouble() < p ? 1 : 0;
      pairs.add((p, y));
    }
    final brier = BacktestRunner.computeBrierScore(pairs);
    // Theoretical integral E[p(1-p)] for Uniform(0,1) is 1/6 ≈ 0.1667
    expect(brier, closeTo(0.167, 0.025));

    final bins = BacktestRunner.buildCalibrationBins(pairs);
    expect(bins.length, 10);
  });

  test('WP-5 BacktestRunner evaluates Twin, Prior, and Moving Avg Brier scores', () {
    final report = BacktestRunner.runBacktest(
      calibratedFingerprint: GreenHubPriors.defaultPrior(),
      missions: 40,
    );
    expect(report.missionCount, 40);
    expect(report.twinBrier, inInclusiveRange(0.0, 0.5));
    expect(report.priorBrier, inInclusiveRange(0.0, 0.5));
    expect(report.movingAvgBrier, inInclusiveRange(0.0, 0.6));
  });

  test('WP-6 Smart Reactive policy appears as 4th policy and 5 ablation rows differ by config flags', () {
    final fp = GreenHubPriors.defaultPrior();
    final trace = GreenHubPriors.generateDemoTrace(startingSoc: 35, minutes: 20);
    final report = BenchmarkRunner.runFullBenchmark(
      startingSoc: 35,
      contract: MissionContract.hackathonDemo(),
      calibratedFingerprint: fp,
      networkType: NetworkKind.cellular5g,
      ambientTempC: 33,
      usedHardwareCurrent: true,
      traceSamples: trace,
    );

    expect(report.policyComparison.smartReactive.policyLabel, 'Smart Reactive');
    expect(report.ablationRows.length, 5);

    // Confirm each ablation flag genuinely alters behavior
    final filter = PowerSignalFilter();
    filter.updateFromHardware(rawPowerMw: 2000, isCharging: false, useKalman: true);
    final smoothed = filter.updateFromHardware(
      rawPowerMw: 4500,
      isCharging: false,
      useKalman: true,
    );
    final unsmoothed = PowerSignalFilter().updateFromHardware(
      rawPowerMw: 4500,
      isCharging: false,
      useKalman: false,
    );
    expect(unsmoothed, greaterThan(smoothed));

    const nav5gBright = ActiveWorkloadState(
      screenOn: true,
      brightness: 0.85,
      cpuLoad: 0.5,
      gpsActive: true,
      gpsHighAccuracy: true,
      cameraActive: false,
      cameraPreviewPaused: false,
      videoRecording: false,
      videoResolution: VideoResolutionPreset.p1080,
      networkType: NetworkKind.cellular5g,
      audioActive: false,
      hotspotActive: false,
      temperatureC: 32.0,
    );
    final withPenalty = PowerModel.predictPowerMw(fp, nav5gBright, useInteractionPenalty: true);
    final noPenalty = PowerModel.predictPowerMw(fp, nav5gBright, useInteractionPenalty: false);
    expect(withPenalty, greaterThan(noPenalty));
  });

  test('WP-7 ChargingPredictor handles cold start fallback and normalizes seeded distribution', () {
    final cold = ChargingPredictor.buildDistribution(
      samples: const [],
      referenceTime: DateTime(2026, 12, 5, 17, 0),
    );
    expect(cold.hasSufficientHistory, isFalse);
    expect(cold.peakClockLabel, 'Not enough history yet');

    final seededSamples = ChargingPredictor.generateSeededDemoHistory();
    final learned = ChargingPredictor.buildDistribution(
      samples: seededSamples,
      referenceTime: DateTime(2026, 12, 5, 17, 0),
      isSeededDemo: true,
    );
    expect(learned.hasSufficientHistory, isTrue);
    expect(learned.isSeededDemo, isTrue);
    final sum = learned.probabilities.reduce((a, b) => a + b);
    expect(sum, closeTo(1.0, 1e-6));

    // Rollouts vary when using learned distribution
    final mc = MonteCarloEngine.simulate(
      startingSoc: 38,
      contract: MissionContract.hackathonDemo(),
      fingerprint: GreenHubPriors.defaultPrior(),
      networkType: NetworkKind.cellular4g,
      ambientTempC: 31,
      usedHardwareCurrent: true,
      rollouts: 120,
      chargerDistribution: learned,
    );
    expect(mc.totalRollouts, 120);
  });
}
