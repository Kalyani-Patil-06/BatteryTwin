import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/greenhub_priors.dart';
import '../data/platform_telemetry.dart';
import '../data/twin_database.dart';
import '../models/lever_action.dart';
import '../models/mission_contract.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import '../twin/benchmark_runner.dart';
import '../twin/policy_engine.dart';
import '../twin/power_model.dart';
import '../twin/routine_profiler.dart';

class TwinState {
  const TwinState({
    required this.latestSample,
    required this.recentSamples,
    required this.fingerprint,
    required this.routineProfile,
    required this.contract,
    required this.policyPlan,
    required this.benchmarkReport,
    required this.calibrationHistory,
    required this.demoTraceMode,
    required this.simulatedStartSoc,
    required this.foregroundSamplerActive,
    required this.missionRunning,
    required this.missionElapsedSeconds,
    required this.driftAssessment,
    required this.surpriseDriftInjected,
    required this.timeWarpPlaying,
    required this.timeWarpMinute,
    required this.gpsRunnerActive,
    required this.cameraRunnerActive,
    required this.activeBrightness,
    required this.gpsDistanceFilterMeters,
    required this.videoPreset,
    required this.cameraPreviewPaused,
    required this.syncDeferred,
  });

  final TelemetrySample latestSample;
  final List<TelemetrySample> recentSamples;
  final PowerFingerprint fingerprint;
  final RoutineProfile routineProfile;
  final MissionContract contract;
  final PolicyPlan policyPlan;
  final DualBenchmarkReport benchmarkReport;
  final List<CalibrationHistoryEntry> calibrationHistory;
  final bool demoTraceMode;
  final double simulatedStartSoc;
  final bool foregroundSamplerActive;
  final bool missionRunning;
  final int missionElapsedSeconds;
  final DriftAssessment driftAssessment;
  final bool surpriseDriftInjected;
  final bool timeWarpPlaying;
  final int timeWarpMinute;
  final bool gpsRunnerActive;
  final bool cameraRunnerActive;
  final double activeBrightness;
  final int gpsDistanceFilterMeters;
  final VideoResolutionPreset videoPreset;
  final bool cameraPreviewPaused;
  final bool syncDeferred;

  double get effectiveStartingSoc =>
      demoTraceMode ? simulatedStartSoc : latestSample.batteryLevel.toDouble();

  TwinState copyWith({
    TelemetrySample? latestSample,
    List<TelemetrySample>? recentSamples,
    PowerFingerprint? fingerprint,
    RoutineProfile? routineProfile,
    MissionContract? contract,
    PolicyPlan? policyPlan,
    DualBenchmarkReport? benchmarkReport,
    List<CalibrationHistoryEntry>? calibrationHistory,
    bool? demoTraceMode,
    double? simulatedStartSoc,
    bool? foregroundSamplerActive,
    bool? missionRunning,
    int? missionElapsedSeconds,
    DriftAssessment? driftAssessment,
    bool? surpriseDriftInjected,
    bool? timeWarpPlaying,
    int? timeWarpMinute,
    bool? gpsRunnerActive,
    bool? cameraRunnerActive,
    double? activeBrightness,
    int? gpsDistanceFilterMeters,
    VideoResolutionPreset? videoPreset,
    bool? cameraPreviewPaused,
    bool? syncDeferred,
  }) {
    return TwinState(
      latestSample: latestSample ?? this.latestSample,
      recentSamples: recentSamples ?? this.recentSamples,
      fingerprint: fingerprint ?? this.fingerprint,
      routineProfile: routineProfile ?? this.routineProfile,
      contract: contract ?? this.contract,
      policyPlan: policyPlan ?? this.policyPlan,
      benchmarkReport: benchmarkReport ?? this.benchmarkReport,
      calibrationHistory: calibrationHistory ?? this.calibrationHistory,
      demoTraceMode: demoTraceMode ?? this.demoTraceMode,
      simulatedStartSoc: simulatedStartSoc ?? this.simulatedStartSoc,
      foregroundSamplerActive:
          foregroundSamplerActive ?? this.foregroundSamplerActive,
      missionRunning: missionRunning ?? this.missionRunning,
      missionElapsedSeconds:
          missionElapsedSeconds ?? this.missionElapsedSeconds,
      driftAssessment: driftAssessment ?? this.driftAssessment,
      surpriseDriftInjected:
          surpriseDriftInjected ?? this.surpriseDriftInjected,
      timeWarpPlaying: timeWarpPlaying ?? this.timeWarpPlaying,
      timeWarpMinute: timeWarpMinute ?? this.timeWarpMinute,
      gpsRunnerActive: gpsRunnerActive ?? this.gpsRunnerActive,
      cameraRunnerActive: cameraRunnerActive ?? this.cameraRunnerActive,
      activeBrightness: activeBrightness ?? this.activeBrightness,
      gpsDistanceFilterMeters:
          gpsDistanceFilterMeters ?? this.gpsDistanceFilterMeters,
      videoPreset: videoPreset ?? this.videoPreset,
      cameraPreviewPaused: cameraPreviewPaused ?? this.cameraPreviewPaused,
      syncDeferred: syncDeferred ?? this.syncDeferred,
    );
  }
}

final twinControllerProvider = NotifierProvider<TwinController, TwinState>(
  TwinController.new,
);

class TwinController extends Notifier<TwinState> {
  final PlatformTelemetryBridge _bridge = PlatformTelemetryBridge();
  Timer? _pollTimer;
  Timer? _timeWarpTimer;
  Timer? _missionTimer;
  int _traceCursor = 0;
  late List<TelemetrySample> _demoTrace;

  @override
  TwinState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _timeWarpTimer?.cancel();
      _missionTimer?.cancel();
    });

    _demoTrace = GreenHubPriors.generateDemoTrace(startingSoc: 38, minutes: 25);
    final initialFp = GreenHubPriors.defaultPrior();
    final initialContract = MissionContract.hackathonDemo();
    final initialSample = _demoTrace.last;
    const startSoc = 38.0;

    final initialPlan = PolicyEngine.planMission(
      startingSoc: startSoc,
      contract: initialContract,
      fingerprint: initialFp,
      networkType: initialSample.networkType,
      ambientTempC: initialSample.temperatureC,
      usedHardwareCurrent: true,
      fullRollouts: 800,
    );

    final initialBenchmark = BenchmarkRunner.runFullBenchmark(
      startingSoc: startSoc,
      contract: initialContract,
      calibratedFingerprint: initialFp,
      networkType: initialSample.networkType,
      ambientTempC: initialSample.temperatureC,
      usedHardwareCurrent: true,
      traceSamples: _demoTrace,
    );

    Future.microtask(_bootstrap);

    return TwinState(
      latestSample: initialSample,
      recentSamples: _demoTrace,
      fingerprint: initialFp,
      routineProfile: RoutineProfile.initialFallback(),
      contract: initialContract,
      policyPlan: initialPlan,
      benchmarkReport: initialBenchmark,
      calibrationHistory: const [],
      demoTraceMode: false,
      simulatedStartSoc: startSoc,
      foregroundSamplerActive: false,
      missionRunning: false,
      missionElapsedSeconds: 0,
      driftAssessment: const DriftAssessment(
        isDrifting: false,
        driftRatioPct: 0.0,
        message: 'Digital twin initialized from GreenHub priors.',
      ),
      surpriseDriftInjected: false,
      timeWarpPlaying: false,
      timeWarpMinute: 0,
      gpsRunnerActive: false,
      cameraRunnerActive: false,
      activeBrightness: 0.78,
      gpsDistanceFilterMeters: 0,
      videoPreset: VideoResolutionPreset.p1080,
      cameraPreviewPaused: false,
      syncDeferred: false,
    );
  }

  Future<void> _bootstrap() async {
    try {
      final dbFp = await TwinDatabase.instance.loadFingerprint();
      final dbSamples = await TwinDatabase.instance.getRecentSamples(limit: 120);
      final calHist =
          await TwinDatabase.instance.getCalibrationHistory(limit: 40);

      if (dbFp != null) {
        state = state.copyWith(fingerprint: dbFp);
      }
      if (dbSamples.isNotEmpty) {
        state = state.copyWith(
          recentSamples: dbSamples,
          latestSample: dbSamples.last,
        );
      }
      if (calHist.isNotEmpty) {
        state = state.copyWith(calibrationHistory: calHist);
      }
    } catch (_) {
      // Ignore DB init issues on desktop/test environments
    }

    await refreshSampleAndUsage();
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => refreshSampleAndUsage(),
    );
  }

  Future<void> refreshSampleAndUsage() async {
    TelemetrySample sample;
    if (state.demoTraceMode) {
      sample = _demoTrace[_traceCursor % _demoTrace.length].copyWith(
        timestamp: DateTime.now(),
        batteryLevel: state.simulatedStartSoc.round(),
      );
      _traceCursor++;
    } else {
      sample = await _bridge.readLiveSample(
        fingerprint: state.fingerprint,
        isGpsActive: state.gpsRunnerActive,
        isCameraActive: state.cameraRunnerActive,
        cpuLoadEstimate: state.missionRunning ? 0.62 : 0.24,
      );
    }

    final updatedSamples = [...state.recentSamples, sample];
    if (updatedSamples.length > 120) {
      updatedSamples.removeAt(0);
    }

    final predictedMw = PowerModel.predictSampleMw(state.fingerprint, sample);
    var updatedFp = state.fingerprint;
    if (!sample.isCharging && sample.filteredPowerMw > 80) {
      updatedFp = PowerModel.calibrateStep(
        current: state.fingerprint,
        sample: sample,
      );
    }

    final drift = PolicyEngine.assessLiveDrift(
      predictedPowerMw: predictedMw,
      observedPowerMw: state.surpriseDriftInjected
          ? predictedMw * 1.28
          : sample.filteredPowerMw,
    );

    final hasUsage = await _bridge.hasUsagePermission();
    final usageRaw =
        hasUsage ? await _bridge.getUsageStats() : <Map<String, dynamic>>[];
    final profile = RoutineProfiler.buildProfile(
      samples: updatedSamples,
      rawAppUsage: usageRaw,
      usageStatsGranted: hasUsage,
    );

    try {
      await TwinDatabase.instance.insertSample(sample);
      await TwinDatabase.instance.saveFingerprint(updatedFp);
      final maePct = ((predictedMw - sample.filteredPowerMw).abs() /
              sample.filteredPowerMw.clamp(100, 10000)) *
          100.0;
      await TwinDatabase.instance.logCalibrationPoint(
        timestamp: sample.timestamp,
        predictedPowerMw: predictedMw,
        observedPowerMw: sample.filteredPowerMw,
        maePct: maePct,
      );
    } catch (_) {}

    state = state.copyWith(
      latestSample: sample,
      recentSamples: updatedSamples,
      fingerprint: updatedFp,
      routineProfile: profile,
      driftAssessment: drift,
    );

    if (state.missionRunning && drift.isDrifting) {
      _applyPolicyLeversToRunner(escalate: true);
    }

    _recomputeForecasts();
  }

  void toggleDemoTraceMode(bool enabled) {
    state = state.copyWith(demoTraceMode: enabled);
    refreshSampleAndUsage();
  }

  void setSimulatedStartSoc(double soc) {
    state = state.copyWith(simulatedStartSoc: soc.clamp(10.0, 100.0));
    _recomputeForecasts();
  }

  void updateContract(MissionContract contract) {
    state = state.copyWith(contract: contract);
    _recomputeForecasts();
  }

  void applyRoutineDefaultsToMission() {
    final personalized = RoutineProfiler.personalizeMission(
      state.contract,
      state.routineProfile,
    );
    updateContract(personalized);
  }

  Future<void> runCalibrationBurst() async {
    var fp = state.fingerprint;
    final burstSamples = GreenHubPriors.generateDemoTrace(
      startingSoc: state.effectiveStartingSoc.round(),
      minutes: 10,
    );
    for (final s in burstSamples) {
      fp = PowerModel.calibrateStep(current: fp, sample: s, learningRate: 0.14);
    }
    state = state.copyWith(fingerprint: fp);
    try {
      await TwinDatabase.instance.saveFingerprint(fp);
    } catch (_) {}
    _recomputeForecasts();
  }

  Future<void> toggleForegroundSampler(bool enable) async {
    await _bridge.setForegroundSampler(enable);
    state = state.copyWith(foregroundSamplerActive: enable);
  }

  void toggleSurpriseDrift(bool inject) {
    state = state.copyWith(surpriseDriftInjected: inject);
    _recomputeForecasts();
    if (state.missionRunning && inject) {
      _applyPolicyLeversToRunner(escalate: true);
    }
  }

  void startTimeWarpReplay() {
    _timeWarpTimer?.cancel();
    final horizon = state.contract.totalHorizonMinutes;
    state = state.copyWith(timeWarpPlaying: true, timeWarpMinute: 0);

    _timeWarpTimer = Timer.periodic(const Duration(milliseconds: 240), (t) {
      final next = state.timeWarpMinute + 2;
      if (next >= horizon) {
        t.cancel();
        state = state.copyWith(
          timeWarpPlaying: false,
          timeWarpMinute: horizon,
        );
      } else {
        // At 1/3rd through replay, if drift toggle is active, reflect drift escalation
        if (next == 36 && state.surpriseDriftInjected) {
          _recomputeForecasts();
        }
        state = state.copyWith(timeWarpMinute: next);
      }
    });
  }

  void stopTimeWarpReplay() {
    _timeWarpTimer?.cancel();
    state = state.copyWith(timeWarpPlaying: false, timeWarpMinute: 0);
  }

  void setRunnerHardwareState({
    bool? gpsActive,
    bool? cameraActive,
  }) {
    state = state.copyWith(
      gpsRunnerActive: gpsActive ?? state.gpsRunnerActive,
      cameraRunnerActive: cameraActive ?? state.cameraRunnerActive,
    );
  }

  Future<void> startMissionRunner() async {
    state = state.copyWith(
      missionRunning: true,
      missionElapsedSeconds: 0,
      gpsRunnerActive: true,
    );
    await _applyPolicyLeversToRunner(escalate: false);

    _missionTimer?.cancel();
    _missionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(
        missionElapsedSeconds: state.missionElapsedSeconds + 1,
      );
    });
  }

  Future<void> stopMissionRunner() async {
    _missionTimer?.cancel();
    await _bridge.resetAppBrightness();
    state = state.copyWith(
      missionRunning: false,
      gpsRunnerActive: false,
      cameraRunnerActive: false,
      cameraPreviewPaused: false,
      syncDeferred: false,
      gpsDistanceFilterMeters: 0,
      activeBrightness: 0.78,
      videoPreset: VideoResolutionPreset.p1080,
    );
  }

  Future<void> _applyPolicyLeversToRunner({required bool escalate}) async {
    var brightness = 0.78;
    var gpsDist = 0;
    var videoPreset = VideoResolutionPreset.p1080;
    var previewPaused = false;
    var syncDeferred = false;

    for (final lever in state.policyPlan.selectedLevers) {
      switch (lever.type) {
        case LeverType.dimScreen:
          brightness = escalate ? 0.35 : 0.48;
        case LeverType.adaptiveMapDim:
          brightness = brightness > 0.40 ? 0.40 : brightness;
        case LeverType.relaxGpsInterval:
          gpsDist = escalate ? 30 : 20;
        case LeverType.capVideo720p:
          videoPreset = VideoResolutionPreset.p720;
        case LeverType.pauseCameraPreview:
          previewPaused = escalate;
        case LeverType.deferBackgroundSync:
          syncDeferred = true;
        case LeverType.throttleAnalytics:
        case LeverType.advisorySwitch4g:
        case LeverType.advisorySystemSaver:
          break;
      }
    }

    if (escalate) {
      brightness = brightness.clamp(state.contract.constraints.minBrightness, 0.42);
      gpsDist = gpsDist < 25 ? 25 : gpsDist;
      syncDeferred = true;
    }

    await _bridge.setAppBrightness(brightness);
    state = state.copyWith(
      activeBrightness: brightness,
      gpsDistanceFilterMeters: gpsDist,
      videoPreset: videoPreset,
      cameraPreviewPaused: previewPaused,
      syncDeferred: syncDeferred,
    );
  }

  Future<void> openUsageAccessSettings() => _bridge.openUsageSettings();
  Future<void> openBatterySaverSettings() => _bridge.openBatterySaverSettings();
  Future<void> openNetworkSettings() => _bridge.openNetworkSettings();

  void _recomputeForecasts() {
    final startSoc = state.effectiveStartingSoc;
    final usedHw = state.demoTraceMode ||
        state.latestSample.powerSource == PowerMeasurementSource.hardwareCurrent;
    final driftMult = state.surpriseDriftInjected ? 1.24 : 1.0;

    final plan = PolicyEngine.planMission(
      startingSoc: startSoc,
      contract: state.contract,
      fingerprint: state.fingerprint,
      networkType: state.latestSample.networkType,
      ambientTempC: state.latestSample.temperatureC,
      usedHardwareCurrent: usedHw,
      extraDriftMultiplier: driftMult,
      fullRollouts: 800,
    );

    final bench = BenchmarkRunner.runFullBenchmark(
      startingSoc: startSoc,
      contract: state.contract,
      calibratedFingerprint: state.fingerprint,
      networkType: state.latestSample.networkType,
      ambientTempC: state.latestSample.temperatureC,
      usedHardwareCurrent: usedHw,
      traceSamples: state.recentSamples,
    );

    state = state.copyWith(
      policyPlan: plan,
      benchmarkReport: bench,
    );
  }
}
