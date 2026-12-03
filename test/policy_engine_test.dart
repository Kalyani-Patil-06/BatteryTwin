import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/lever_action.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/benchmark_runner.dart';
import 'package:batterytwin/core/twin/policy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PolicyEngine improves survival probability while respecting 1080p comfort floor', () {
    final fp = GreenHubPriors.defaultPrior();
    final baseContract = MissionContract.hackathonDemo();
    final strictContract = baseContract.copyWith(
      constraints: baseContract.constraints.copyWith(
        minVideoResolution: VideoResolutionPreset.p1080,
      ),
    );

    final plan = PolicyEngine.planMission(
      startingSoc: 28,
      contract: strictContract,
      fingerprint: fp,
      networkType: NetworkKind.cellular5g,
      ambientTempC: 33,
      usedHardwareCurrent: true,
      fullRollouts: 400,
    );

    expect(
      plan.optimizedForecast.successProbability,
      greaterThanOrEqualTo(plan.baselineForecast.successProbability),
    );
    expect(
      plan.selectedLevers.any((l) => l.type == LeverType.capVideo720p),
      isFalse,
    );
  });

  test('Drift detector triggers re-plan when actual drain exceeds prediction by >=14%', () {
    final ok = PolicyEngine.assessLiveDrift(
      predictedPowerMw: 2000,
      observedPowerMw: 2150,
    );
    final drifting = PolicyEngine.assessLiveDrift(
      predictedPowerMw: 2000,
      observedPowerMw: 2450,
    );

    expect(ok.isDrifting, isFalse);
    expect(drifting.isDrifting, isTrue);
  });

  test('BenchmarkRunner produces both policy and model accuracy comparisons', () {
    final fp = GreenHubPriors.defaultPrior();
    final trace = GreenHubPriors.generateDemoTrace(startingSoc: 32, minutes: 20);
    final report = BenchmarkRunner.runFullBenchmark(
      startingSoc: 32,
      contract: MissionContract.hackathonDemo(),
      calibratedFingerprint: fp,
      networkType: NetworkKind.cellular4g,
      ambientTempC: 32,
      usedHardwareCurrent: true,
      traceSamples: trace,
    );

    expect(report.modelComparison.length, 3);
    expect(
      report.policyComparison.batteryTwin.successProbability,
      greaterThanOrEqualTo(report.policyComparison.unmanaged.successProbability),
    );
  });
}
