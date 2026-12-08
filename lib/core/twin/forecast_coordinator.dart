import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import 'benchmark_runner.dart';
import 'charging_predictor.dart';
import 'policy_engine.dart';

class ForecastBundle {
  const ForecastBundle({
    required this.plan,
    required this.benchmark,
    required this.cacheKey,
    required this.fromCache,
  });

  final PolicyPlan plan;
  final DualBenchmarkReport benchmark;
  final String cacheKey;
  final bool fromCache;
}

class ForecastInput {
  const ForecastInput({
    required this.startingSoc,
    required this.contract,
    required this.fingerprint,
    required this.networkType,
    required this.ambientTempC,
    required this.usedHardwareCurrent,
    required this.extraDriftMultiplier,
    required this.traceSamples,
    this.fullRollouts = 800,
    this.chargerDistribution,
  });

  final double startingSoc;
  final MissionContract contract;
  final PowerFingerprint fingerprint;
  final NetworkKind networkType;
  final double ambientTempC;
  final bool usedHardwareCurrent;
  final double extraDriftMultiplier;
  final List<TelemetrySample> traceSamples;
  final int fullRollouts;
  final ChargingOpportunityDistribution? chargerDistribution;

  String buildCacheKey() {
    final segKey = contract.segments
        .map(
          (s) =>
              '${s.activity.name}:${s.durationMinutes}:${s.targetBrightness.toStringAsFixed(2)}:${s.videoResolution.name}:${s.gpsHighAccuracy}',
        )
        .join('|');
    final c = contract.constraints;
    final constraintKey =
        '${c.minVideoResolution.name}:${c.minBrightness.toStringAsFixed(2)}:${c.allowGpsRelaxation}:${c.allowPreviewPause}:${c.allowSyncDeferral}:${c.allowAutoDimWhenStationary}';
    final fpKey =
        '${fingerprint.baselineIdleMw.toStringAsFixed(1)}:${fingerprint.screenMaxBrightnessMw.toStringAsFixed(1)}:${fingerprint.cpuActiveMw.toStringAsFixed(1)}:${fingerprint.gpsHighFreqMw.toStringAsFixed(1)}:${fingerprint.cameraPreviewMw.toStringAsFixed(1)}:${fingerprint.network4gMw.toStringAsFixed(1)}:${fingerprint.network5gMw.toStringAsFixed(1)}:${fingerprint.interactionNav5gBrightMw.toStringAsFixed(1)}:${fingerprint.calibrationSamples}';
    final traceTail = traceSamples.isEmpty
        ? '0'
        : '${traceSamples.length}:${traceSamples.last.filteredPowerMw.round()}';
    final chargerKey = chargerDistribution == null
        ? 'manual'
        : '${chargerDistribution!.observedPlugIns}:${chargerDistribution!.peakClockLabel}:${chargerDistribution!.isSeededDemo}';

    return [
      startingSoc.toStringAsFixed(1),
      contract.id,
      contract.chargerAvailableAtMinute,
      contract.requiredEndSocPercent.toStringAsFixed(1),
      segKey,
      constraintKey,
      fpKey,
      networkType.name,
      ambientTempC.toStringAsFixed(1),
      usedHardwareCurrent,
      extraDriftMultiplier.toStringAsFixed(2),
      traceTail,
      chargerKey,
      fullRollouts,
    ].join('#');
  }
}

typedef ForecastExecutor = Future<ForecastBundle> Function(ForecastInput input);

class ForecastCoordinator {
  ForecastCoordinator({
    this.debounceDuration = const Duration(milliseconds: 300),
    ForecastExecutor? executor,
  }) : _executor = executor ?? _defaultIsolateExecutor;

  final Duration debounceDuration;
  final ForecastExecutor _executor;

  final Map<String, ForecastBundle> _cache = {};
  Timer? _debounceTimer;
  int _epoch = 0;

  int planMissionCalls = 0;
  int cacheHits = 0;
  int staleResultsDiscarded = 0;

  static Future<ForecastBundle> _defaultIsolateExecutor(ForecastInput input) {
    return Isolate.run(() {
      final plan = PolicyEngine.planMission(
        startingSoc: input.startingSoc,
        contract: input.contract,
        fingerprint: input.fingerprint,
        networkType: input.networkType,
        ambientTempC: input.ambientTempC,
        usedHardwareCurrent: input.usedHardwareCurrent,
        extraDriftMultiplier: input.extraDriftMultiplier,
        fullRollouts: input.fullRollouts,
        chargerDistribution: input.chargerDistribution,
      );
      final benchmark = BenchmarkRunner.runFullBenchmark(
        startingSoc: input.startingSoc,
        contract: input.contract,
        calibratedFingerprint: input.fingerprint,
        networkType: input.networkType,
        ambientTempC: input.ambientTempC,
        usedHardwareCurrent: input.usedHardwareCurrent,
        traceSamples: input.traceSamples,
        existingPlan: plan,
        chargerDistribution: input.chargerDistribution,
      );
      return ForecastBundle(
        plan: plan,
        benchmark: benchmark,
        cacheKey: input.buildCacheKey(),
        fromCache: false,
      );
    });
  }

  Future<ForecastBundle?> schedule({
    required ForecastInput input,
    required bool immediate,
    void Function(ForecastBundle bundle)? onResult,
  }) {
    _epoch++;
    final myEpoch = _epoch;
    _debounceTimer?.cancel();

    final key = input.buildCacheKey();
    final cached = _cache[key];
    if (cached != null) {
      cacheHits++;
      final hit = ForecastBundle(
        plan: cached.plan,
        benchmark: cached.benchmark,
        cacheKey: key,
        fromCache: true,
      );
      onResult?.call(hit);
      return Future.value(hit);
    }

    if (immediate) {
      return _runForEpoch(input, key, myEpoch, onResult);
    }

    final completer = Completer<ForecastBundle?>();
    _debounceTimer = Timer(debounceDuration, () async {
      final res = await _runForEpoch(input, key, myEpoch, onResult);
      if (!completer.isCompleted) {
        completer.complete(res);
      }
    });
    return completer.future;
  }

  Future<ForecastBundle?> _runForEpoch(
    ForecastInput input,
    String key,
    int myEpoch,
    void Function(ForecastBundle bundle)? onResult,
  ) async {
    if (myEpoch != _epoch) {
      staleResultsDiscarded++;
      return null;
    }

    planMissionCalls++;
    debugPrint('[BatteryTwin] planMission call #$planMissionCalls (epoch $myEpoch)');

    final bundle = await _executor(input);
    if (myEpoch != _epoch) {
      staleResultsDiscarded++;
      return null;
    }

    if (_cache.length > 24) {
      _cache.remove(_cache.keys.first);
    }
    _cache[key] = bundle;
    onResult?.call(bundle);
    return bundle;
  }

  void dispose() {
    _debounceTimer?.cancel();
  }
}
