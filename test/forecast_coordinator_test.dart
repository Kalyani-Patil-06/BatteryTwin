import 'dart:async';

import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/benchmark_runner.dart';
import 'package:batterytwin/core/twin/forecast_coordinator.dart';
import 'package:batterytwin/core/twin/monte_carlo_engine.dart';
import 'package:batterytwin/core/twin/policy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

ForecastInput _makeInput(double startSoc) {
  final fp = GreenHubPriors.defaultPrior();
  return ForecastInput(
    startingSoc: startSoc,
    contract: MissionContract.hackathonDemo(),
    fingerprint: fp,
    networkType: NetworkKind.cellular4g,
    ambientTempC: 31.0,
    usedHardwareCurrent: true,
    extraDriftMultiplier: 1.0,
    traceSamples: const [],
    fullRollouts: 120,
  );
}

ForecastBundle _syncBundle(ForecastInput input) {
  final plan = PolicyEngine.planMission(
    startingSoc: input.startingSoc,
    contract: input.contract,
    fingerprint: input.fingerprint,
    networkType: input.networkType,
    ambientTempC: input.ambientTempC,
    usedHardwareCurrent: input.usedHardwareCurrent,
    fullRollouts: input.fullRollouts,
  );
  final bench = BenchmarkRunner.runFullBenchmark(
    startingSoc: input.startingSoc,
    contract: input.contract,
    calibratedFingerprint: input.fingerprint,
    networkType: input.networkType,
    ambientTempC: input.ambientTempC,
    usedHardwareCurrent: input.usedHardwareCurrent,
    traceSamples: input.traceSamples,
    existingPlan: plan,
  );
  return ForecastBundle(
    plan: plan,
    benchmark: bench,
    cacheKey: input.buildCacheKey(),
    fromCache: false,
  );
}

void main() {
  test('ForecastCoordinator debounces rapid slider updates into a single planMission call', () async {
    final coordinator = ForecastCoordinator(
      debounceDuration: const Duration(milliseconds: 60),
      executor: (input) async => _syncBundle(input),
    );

    ForecastBundle? latest;
    unawaited(coordinator.schedule(
      input: _makeInput(40),
      immediate: false,
      onResult: (b) => latest = b,
    ));
    unawaited(coordinator.schedule(
      input: _makeInput(39),
      immediate: false,
      onResult: (b) => latest = b,
    ));
    final settled = await coordinator.schedule(
      input: _makeInput(38),
      immediate: false,
      onResult: (b) => latest = b,
    );

    expect(coordinator.planMissionCalls, 1);
    expect(settled?.plan.baselineForecast.timeline.first.p50, closeTo(38.0, 0.5));
    expect(latest?.cacheKey, settled?.cacheKey);
    coordinator.dispose();
  });

  test('ForecastCoordinator discards stale in-flight results when newer input arrives', () async {
    final firstCompleter = Completer<ForecastBundle>();
    final secondCompleter = Completer<ForecastBundle>();
    var callIndex = 0;

    final coordinator = ForecastCoordinator(
      debounceDuration: Duration.zero,
      executor: (input) {
        callIndex++;
        return callIndex == 1 ? firstCompleter.future : secondCompleter.future;
      },
    );

    final received = <double>[];
    final f1 = coordinator.schedule(
      input: _makeInput(45),
      immediate: true,
      onResult: (b) => received.add(b.plan.baselineForecast.timeline.first.p50),
    );
    final f2 = coordinator.schedule(
      input: _makeInput(35),
      immediate: true,
      onResult: (b) => received.add(b.plan.baselineForecast.timeline.first.p50),
    );

    // Resolve #2 first, then #1 (stale)
    secondCompleter.complete(_syncBundle(_makeInput(35)));
    firstCompleter.complete(_syncBundle(_makeInput(45)));

    final res1 = await f1;
    final res2 = await f2;

    expect(res1, isNull);
    expect(res2, isNotNull);
    expect(coordinator.staleResultsDiscarded, 1);
    expect(received.length, 1);
    expect(received.first, closeTo(35.0, 0.5));
    coordinator.dispose();
  });

  test('ForecastCoordinator caches rollouts across identical visual/non-physics refreshes', () async {
    final coordinator = ForecastCoordinator(
      debounceDuration: Duration.zero,
      executor: (input) async => _syncBundle(input),
    );

    final first = await coordinator.schedule(input: _makeInput(38), immediate: true);
    final second = await coordinator.schedule(input: _makeInput(38), immediate: true);

    expect(first?.fromCache, isFalse);
    expect(second?.fromCache, isTrue);
    expect(coordinator.planMissionCalls, 1);
    expect(coordinator.cacheHits, 1);
    coordinator.dispose();
  });

  test('MonteCarloEngine.simulateAsync executes in a background isolate', () async {
    final fp = GreenHubPriors.defaultPrior();
    final res = await MonteCarloEngine.simulateAsync(
      startingSoc: 42,
      contract: MissionContract.hackathonDemo(),
      fingerprint: fp,
      networkType: NetworkKind.cellular4g,
      ambientTempC: 31,
      usedHardwareCurrent: true,
      rollouts: 200,
    );
    expect(res.totalRollouts, 200);
    expect(res.timeline, isNotEmpty);
  });

  test('Provenance metadata tags every prior honestly and flips to learned when calibrated', () {
    final initial = GreenHubPriors.defaultPrior();
    expect(initial.sourceLabel, 'Initial priors, calibrated on-device');
    final initialEntries = GreenHubPriors.buildProvenanceEntries(initial);
    expect(initialEntries.length, 12);
    expect(
      initialEntries.any((e) => e.provenance == PriorProvenance.learnedOnDevice),
      isFalse,
    );

    final calibrated = initial.copyWith(calibrationSamples: 5);
    final calibratedEntries = GreenHubPriors.buildProvenanceEntries(calibrated);
    expect(
      calibratedEntries.any((e) => e.provenance == PriorProvenance.learnedOnDevice),
      isTrue,
    );
  });
}
