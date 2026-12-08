import 'dart:async';
import 'dart:isolate';

import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/greenhub_priors.dart';
import '../data/platform_telemetry.dart';
import '../data/twin_database.dart';
import '../models/lever_action.dart';
import '../models/mission_contract.dart';
import '../models/mission_receipt.dart';
import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import '../twin/backtest_runner.dart';
import '../twin/benchmark_runner.dart';
import '../twin/charging_predictor.dart';
import '../twin/experiment_protocol.dart';
import '../twin/experiment_runner.dart';
import '../twin/forecast_coordinator.dart';
import '../twin/policy_engine.dart';
import '../twin/power_model.dart';
import '../twin/routine_profiler.dart';
import '../twin/shutdown_guard.dart';
import '../twin/sync_queue.dart';
import '../twin/video_recorder_service.dart';

class TwinState {
  const TwinState({
    required this.latestSample,
    required this.recentSamples,
    required this.fingerprint,
    required this.routineProfile,
    required this.contract,
    required this.policyPlan,
    required this.benchmarkReport,
    required this.backtestReport,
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
    required this.chargerDistribution,
    required this.useLearnedCharger,
    required this.seededChargerHistory,
    required this.preflight,
    required this.experimentRuns,
    required this.experimentStats,
    required this.experimentRunning,
    required this.selectedExperimentArm,
    required this.experimentDurationMinutes,
    required this.experimentElapsedSeconds,
    required this.userConfirmedNoHeavyApps,
    required this.deleteRecordingsAfterMission,
    required this.recordingSegmentCount,
    required this.recordingQualityLabel,
    required this.syncQueueDepth,
    required this.syncOldestAgeSeconds,
    required this.syncCompletedCount,
    required this.syncUseLoopback,
    required this.missionReceipts,
    required this.lastGuardMessage,
    this.isForecastUpdating = false,
  });

  final TelemetrySample latestSample;
  final List<TelemetrySample> recentSamples;
  final PowerFingerprint fingerprint;
  final RoutineProfile routineProfile;
  final MissionContract contract;
  final PolicyPlan policyPlan;
  final DualBenchmarkReport benchmarkReport;
  final BacktestReport backtestReport;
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
  final bool isForecastUpdating;

  // WP-7 Charging Opportunity Predictor
  final ChargingOpportunityDistribution chargerDistribution;
  final bool useLearnedCharger;
  final bool seededChargerHistory;

  // WP-4 Live A/B Experiment
  final PreflightEvaluation preflight;
  final List<ExperimentRunSummary> experimentRuns;
  final ExperimentComparisonStats experimentStats;
  final bool experimentRunning;
  final ExperimentArm selectedExperimentArm;
  final int experimentDurationMinutes;
  final int experimentElapsedSeconds;
  final bool userConfirmedNoHeavyApps;

  // WP-2 & WP-3 Video + Sync Queue
  final bool deleteRecordingsAfterMission;
  final int recordingSegmentCount;
  final String recordingQualityLabel;
  final int syncQueueDepth;
  final int syncOldestAgeSeconds;
  final int syncCompletedCount;
  final bool syncUseLoopback;

  // WP-8 & WP-9 Shutdown Guard + Receipts
  final List<MissionReceipt> missionReceipts;
  final String? lastGuardMessage;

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
    BacktestReport? backtestReport,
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
    bool? isForecastUpdating,
    ChargingOpportunityDistribution? chargerDistribution,
    bool? useLearnedCharger,
    bool? seededChargerHistory,
    PreflightEvaluation? preflight,
    List<ExperimentRunSummary>? experimentRuns,
    ExperimentComparisonStats? experimentStats,
    bool? experimentRunning,
    ExperimentArm? selectedExperimentArm,
    int? experimentDurationMinutes,
    int? experimentElapsedSeconds,
    bool? userConfirmedNoHeavyApps,
    bool? deleteRecordingsAfterMission,
    int? recordingSegmentCount,
    String? recordingQualityLabel,
    int? syncQueueDepth,
    int? syncOldestAgeSeconds,
    int? syncCompletedCount,
    bool? syncUseLoopback,
    List<MissionReceipt>? missionReceipts,
    String? lastGuardMessage,
  }) {
    return TwinState(
      latestSample: latestSample ?? this.latestSample,
      recentSamples: recentSamples ?? this.recentSamples,
      fingerprint: fingerprint ?? this.fingerprint,
      routineProfile: routineProfile ?? this.routineProfile,
      contract: contract ?? this.contract,
      policyPlan: policyPlan ?? this.policyPlan,
      benchmarkReport: benchmarkReport ?? this.benchmarkReport,
      backtestReport: backtestReport ?? this.backtestReport,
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
      isForecastUpdating: isForecastUpdating ?? this.isForecastUpdating,
      chargerDistribution: chargerDistribution ?? this.chargerDistribution,
      useLearnedCharger: useLearnedCharger ?? this.useLearnedCharger,
      seededChargerHistory: seededChargerHistory ?? this.seededChargerHistory,
      preflight: preflight ?? this.preflight,
      experimentRuns: experimentRuns ?? this.experimentRuns,
      experimentStats: experimentStats ?? this.experimentStats,
      experimentRunning: experimentRunning ?? this.experimentRunning,
      selectedExperimentArm:
          selectedExperimentArm ?? this.selectedExperimentArm,
      experimentDurationMinutes:
          experimentDurationMinutes ?? this.experimentDurationMinutes,
      experimentElapsedSeconds:
          experimentElapsedSeconds ?? this.experimentElapsedSeconds,
      userConfirmedNoHeavyApps:
          userConfirmedNoHeavyApps ?? this.userConfirmedNoHeavyApps,
      deleteRecordingsAfterMission:
          deleteRecordingsAfterMission ?? this.deleteRecordingsAfterMission,
      recordingSegmentCount:
          recordingSegmentCount ?? this.recordingSegmentCount,
      recordingQualityLabel:
          recordingQualityLabel ?? this.recordingQualityLabel,
      syncQueueDepth: syncQueueDepth ?? this.syncQueueDepth,
      syncOldestAgeSeconds: syncOldestAgeSeconds ?? this.syncOldestAgeSeconds,
      syncCompletedCount: syncCompletedCount ?? this.syncCompletedCount,
      syncUseLoopback: syncUseLoopback ?? this.syncUseLoopback,
      missionReceipts: missionReceipts ?? this.missionReceipts,
      lastGuardMessage: lastGuardMessage ?? this.lastGuardMessage,
    );
  }
}

final twinControllerProvider = NotifierProvider<TwinController, TwinState>(
  TwinController.new,
);

class TwinController extends Notifier<TwinState> {
  final PlatformTelemetryBridge _bridge = PlatformTelemetryBridge();
  final ForecastCoordinator _forecastCoordinator = ForecastCoordinator();
  late final VideoRecorderService _recorder;
  late final DeferredSyncQueue _syncQueue;

  Timer? _pollTimer;
  Timer? _timeWarpTimer;
  Timer? _missionTimer;
  Timer? _experimentTimer;
  int _traceCursor = 0;
  DateTime? _lastUsagePoll;
  late List<TelemetrySample> _demoTrace;

  DateTime? _activeRunStart;
  String _activeRunId = '';
  final List<ExperimentSamplePoint> _activeExperimentSamples = [];
  final List<ComfortSample> _activeComfortSamples = [];
  final List<AppliedLeverLog> _activeLeverLogs = [];
  double _activeBaselineBrightness = 0.70;
  bool _guardTriggeredForCurrentRun = false;
  bool _manualSyncDeferred = false;

  CameraController? get activeVideoController => _recorder.controller;

  @override
  TwinState build() {
    _recorder = VideoRecorderService(
      onSegmentCompleted: (seg) async {
        try {
          await TwinDatabase.instance.insertVideoSegment(seg.toDbMap());
        } catch (_) {}
        state = state.copyWith(
          recordingSegmentCount: _recorder.segments.length,
        );
      },
    );

    _syncQueue = DeferredSyncQueue(
      onJobUpdated: (job) async {
        try {
          await TwinDatabase.instance.upsertSyncJob(job.toDbMap());
        } catch (_) {}
        _syncQueueStateToUi();
      },
    );

    ref.onDispose(() {
      _pollTimer?.cancel();
      _timeWarpTimer?.cancel();
      _missionTimer?.cancel();
      _experimentTimer?.cancel();
      _forecastCoordinator.dispose();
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
      fullRollouts: 500,
    );

    final initialBenchmark = BenchmarkRunner.runFullBenchmark(
      startingSoc: startSoc,
      contract: initialContract,
      calibratedFingerprint: initialFp,
      networkType: initialSample.networkType,
      ambientTempC: initialSample.temperatureC,
      usedHardwareCurrent: true,
      traceSamples: _demoTrace,
      existingPlan: initialPlan,
    );

    final initialBacktest = BacktestRunner.runBacktest(
      calibratedFingerprint: initialFp,
      missions: 120,
    );

    final initialChargerDist = ChargingPredictor.buildDistribution(
      samples: _demoTrace,
      referenceTime: DateTime.now(),
    );

    final initialPreflight = ExperimentProtocol.evaluatePreflight(
      liveSample: initialSample,
      airplaneModeOn: false,
      userConfirmedNoHeavyApps: false,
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
      backtestReport: initialBacktest,
      calibrationHistory: const [],
      demoTraceMode: false,
      simulatedStartSoc: startSoc,
      foregroundSamplerActive: false,
      missionRunning: false,
      missionElapsedSeconds: 0,
      driftAssessment: const DriftAssessment(
        isDrifting: false,
        driftRatioPct: 0.0,
        message: 'Digital twin initialized from initial priors, calibrated on-device.',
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
      chargerDistribution: initialChargerDist,
      useLearnedCharger: false,
      seededChargerHistory: false,
      preflight: initialPreflight,
      experimentRuns: const [],
      experimentStats: ExperimentRunner.computeComparisonStats(const []),
      experimentRunning: false,
      selectedExperimentArm: ExperimentArm.armAUnmanaged,
      experimentDurationMinutes: 20,
      experimentElapsedSeconds: 0,
      userConfirmedNoHeavyApps: false,
      deleteRecordingsAfterMission: true,
      recordingSegmentCount: 0,
      recordingQualityLabel: '1080p 30fps',
      syncQueueDepth: 0,
      syncOldestAgeSeconds: 0,
      syncCompletedCount: 0,
      syncUseLoopback: false,
      missionReceipts: const [],
      lastGuardMessage: null,
    );
  }

  Future<void> _bootstrap() async {
    try {
      final dbFp = await TwinDatabase.instance.loadFingerprint();
      final dbSamples = await TwinDatabase.instance.getRecentSamples(limit: 120);
      final calHist =
          await TwinDatabase.instance.getCalibrationHistory(limit: 40);
      final expRows = await TwinDatabase.instance.getExperimentRuns();
      final rcptRows = await TwinDatabase.instance.getMissionReceipts();

      final expRuns = expRows.map(ExperimentRunSummary.fromDbMap).toList();
      final receipts = rcptRows.map(MissionReceipt.fromDbMap).toList();

      state = state.copyWith(
        fingerprint: dbFp ?? state.fingerprint,
        recentSamples: dbSamples.isNotEmpty ? dbSamples : state.recentSamples,
        latestSample: dbSamples.isNotEmpty ? dbSamples.last : state.latestSample,
        calibrationHistory: calHist,
        experimentRuns: expRuns,
        experimentStats: ExperimentRunner.computeComparisonStats(expRuns),
        selectedExperimentArm:
            ExperimentRunner.computeComparisonStats(expRuns).suggestedNextArm,
        missionReceipts: receipts,
      );
    } catch (_) {}

    await refreshSampleAndUsage();
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => refreshSampleAndUsage(),
    );
  }

  Future<void> refreshSampleAndUsage({bool forceUsageRefresh = false}) async {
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
        isCameraActive: state.cameraRunnerActive || _recorder.isRecording,
        cpuLoadEstimate:
            (state.missionRunning || state.experimentRunning) ? 0.64 : 0.24,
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

    var profile = state.routineProfile;
    final now = DateTime.now();
    if (forceUsageRefresh ||
        _lastUsagePoll == null ||
        now.difference(_lastUsagePoll!).inSeconds >= 60) {
      _lastUsagePoll = now;
      final hasUsage = await _bridge.hasUsagePermission();
      final usageRaw =
          hasUsage ? await _bridge.getUsageStats() : <Map<String, dynamic>>[];
      profile = RoutineProfiler.buildProfile(
        samples: updatedSamples,
        rawAppUsage: usageRaw,
        usageStatsGranted: hasUsage,
      );
    }

    final airplaneOn =
        state.demoTraceMode ? false : await _bridge.isAirplaneModeOn();
    final preflight = _computePreflight(sample, airplaneOn);

    final chargerDist = _buildChargerDistribution(updatedSamples);

    try {
      await TwinDatabase.instance.insertSample(sample);
      if (updatedFp.calibrationSamples != state.fingerprint.calibrationSamples) {
        await TwinDatabase.instance.saveFingerprint(updatedFp);
      }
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

    if (state.experimentRunning) {
      _activeExperimentSamples.add(
        ExperimentSamplePoint(
          timestamp: sample.timestamp,
          soc: sample.batteryLevel,
          voltageMv: sample.voltageMv,
          powerMw: sample.filteredPowerMw,
          tempC: sample.temperatureC,
          chargeCounterUah: sample.chargeCounterUah,
          energyCounterNwh: sample.energyCounterNwh,
        ),
      );
      final vProfile = mapTierToVideoProfile(
        tier: state.selectedExperimentArm == ExperimentArm.armBBatteryTwin
            ? ComfortTier.l2Moderate
            : ComfortTier.l0None,
        comfortFloor: state.contract.constraints.minVideoResolution,
      );
      _activeComfortSamples.add(
        ComfortSample(
          durationSeconds: 6,
          brightness: state.activeBrightness,
          baselineBrightnessB0: _activeBaselineBrightness,
          videoRank: vProfile.rankNormalized,
          baselineVideoRank: 1.0,
          gpsRateHz: state.gpsDistanceFilterMeters > 0 ? 0.25 : 1.0,
          baselineGpsRateHz: 1.0,
        ),
      );
      try {
        await TwinDatabase.instance.insertExperimentSample(
          _activeExperimentSamples.last.toDbMap(_activeRunId),
        );
      } catch (_) {}
    }

    state = state.copyWith(
      latestSample: sample,
      recentSamples: updatedSamples,
      fingerprint: updatedFp,
      routineProfile: profile,
      driftAssessment: drift,
      preflight: preflight,
      chargerDistribution: chargerDist,
    );

    if (state.missionRunning && drift.isDrifting) {
      await _applyPolicyLeversToRunner(escalate: true);
    }

    // Check WP-8 Shutdown Guard during active mission or experiment
    if ((state.missionRunning || state.experimentRunning) &&
        !_guardTriggeredForCurrentRun) {
      final guardCheck = ShutdownGuard.evaluateTrigger(
        liveSocPercent: state.effectiveStartingSoc,
        estimatedCutoffSoc: updatedFp.shutdownCutoffSoc,
        liveForecast: state.policyPlan.optimizedForecast,
      );
      if (guardCheck.triggered) {
        await triggerShutdownGuard(reason: guardCheck.reason);
      }
    }

    if (state.missionRunning || state.experimentRunning) {
      await _syncQueue.evaluatePending(
        networkType: sample.networkType,
        isCharging: sample.isCharging,
      );
    }

    _syncQueueStateToUi();
    _recomputeForecasts(debounced: false);
  }

  PreflightEvaluation _computePreflight(
    TelemetrySample sample,
    bool airplaneOn,
  ) {
    final comparatorArm = state.selectedExperimentArm == ExperimentArm.armAUnmanaged
        ? ExperimentArm.armBBatteryTwin
        : ExperimentArm.armAUnmanaged;
    final priorCompRuns =
        state.experimentRuns.where((r) => r.arm == comparatorArm).toList();
    final prior = priorCompRuns.isNotEmpty ? priorCompRuns.first : null;

    return ExperimentProtocol.evaluatePreflight(
      liveSample: sample,
      airplaneModeOn: airplaneOn,
      userConfirmedNoHeavyApps: state.userConfirmedNoHeavyApps,
      previousOtherArmNetwork: prior?.networkType,
      previousOtherArmTempC: prior?.meanTempC,
      previousOtherArmStartSoc: prior?.startSoc,
    );
  }

  ChargingOpportunityDistribution _buildChargerDistribution(
    List<TelemetrySample> samples,
  ) {
    if (state.seededChargerHistory) {
      return ChargingPredictor.buildDistribution(
        samples: ChargingPredictor.generateSeededDemoHistory(),
        referenceTime: DateTime.now(),
        isSeededDemo: true,
      );
    }
    return ChargingPredictor.buildDistribution(
      samples: samples,
      referenceTime: DateTime.now(),
      isSeededDemo: false,
    );
  }

  void toggleDemoTraceMode(bool enabled) {
    state = state.copyWith(demoTraceMode: enabled);
    refreshSampleAndUsage();
  }

  void setSimulatedStartSoc(double soc) {
    state = state.copyWith(simulatedStartSoc: soc.clamp(10.0, 100.0));
    _recomputeForecasts(debounced: true);
  }

  void updateContract(MissionContract contract, {bool debounced = false}) {
    state = state.copyWith(contract: contract);
    _recomputeForecasts(debounced: debounced);
  }

  void applyRoutineDefaultsToMission() {
    final personalized = RoutineProfiler.personalizeMission(
      state.contract,
      state.routineProfile,
    );
    updateContract(personalized);
  }

  void toggleLearnedCharger(bool useLearned) {
    state = state.copyWith(useLearnedCharger: useLearned);
    _recomputeForecasts(debounced: false);
  }

  void toggleSeededChargerHistory(bool seeded) {
    state = state.copyWith(
      seededChargerHistory: seeded,
      useLearnedCharger: seeded ? true : state.useLearnedCharger,
    );
    final dist = _buildChargerDistribution(state.recentSamples);
    state = state.copyWith(chargerDistribution: dist);
    _recomputeForecasts(debounced: false);
  }

  Future<void> runCalibrationBurst() async {
    var fp = state.fingerprint;
    final liveDischarging = state.recentSamples
        .where((s) => !s.isCharging && s.filteredPowerMw > 80)
        .toList();
    final calibrationFeed = !state.demoTraceMode && liveDischarging.length >= 5
        ? liveDischarging
        : GreenHubPriors.generateDemoTrace(
            startingSoc: state.effectiveStartingSoc.round(),
            minutes: 10,
          );
    for (final s in calibrationFeed) {
      fp = PowerModel.calibrateStep(current: fp, sample: s, learningRate: 0.14);
    }
    state = state.copyWith(fingerprint: fp);
    try {
      await TwinDatabase.instance.saveFingerprint(fp);
    } catch (_) {}
    _recomputeForecasts(debounced: false);
    await rerunBacktestAsync();
  }

  Future<void> rerunBacktestAsync() async {
    final fp = state.fingerprint;
    final meanMw = state.latestSample.filteredPowerMw;
    final runs = List<ExperimentRunSummary>.from(state.experimentRuns);
    final report = await Isolate.run(
      () => BacktestRunner.runBacktest(
        calibratedFingerprint: fp,
        recentMeanPowerMw: meanMw,
        realRuns: runs,
        missions: 120,
      ),
    );
    state = state.copyWith(backtestReport: report);
  }

  Future<void> toggleForegroundSampler(bool enable) async {
    if (enable) {
      await _bridge.requestNotificationPermission();
    }
    await _bridge.setForegroundSampler(enable);
    state = state.copyWith(foregroundSamplerActive: enable);
  }

  void toggleSurpriseDrift(bool inject) {
    state = state.copyWith(surpriseDriftInjected: inject);
    _recomputeForecasts(debounced: false);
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

  void setDeleteRecordingsAfterMission(bool value) {
    _recorder.deleteAfterMission = value;
    state = state.copyWith(deleteRecordingsAfterMission: value);
  }

  void setSyncUseLoopback(bool loopback) {
    _syncQueue.useLoopback = loopback;
    state = state.copyWith(syncUseLoopback: loopback);
  }

  Future<void> setManualSyncDeferred(bool deferred) async {
    _manualSyncDeferred = deferred;
    _syncQueue.setSyncPaused(deferred);
    state = state.copyWith(syncDeferred: deferred);
    if (!deferred && (state.missionRunning || state.experimentRunning)) {
      await _syncQueue.evaluatePending(
        networkType: state.latestSample.networkType,
        isCharging: state.latestSample.isCharging,
      );
      _syncQueueStateToUi();
    }
  }

  void setSelectedExperimentArm(ExperimentArm arm) {
    state = state.copyWith(selectedExperimentArm: arm);
    state = state.copyWith(
      preflight: _computePreflight(state.latestSample, false),
    );
  }

  void setExperimentDurationMinutes(int minutes) {
    state = state.copyWith(
      experimentDurationMinutes: minutes.clamp(10, 60),
    );
  }

  void setUserConfirmedNoHeavyApps(bool confirmed) {
    state = state.copyWith(userConfirmedNoHeavyApps: confirmed);
    state = state.copyWith(
      preflight: _computePreflight(state.latestSample, false),
    );
  }

  Future<String?> startMissionRunner({bool recordVideo = true}) async {
    await _bridge.requestNotificationPermission();
    await _bridge.setKeepScreenOn(true);
    _activeRunStart = DateTime.now();
    _activeRunId = 'mission_${_activeRunStart!.millisecondsSinceEpoch}';
    _activeLeverLogs.clear();
    _guardTriggeredForCurrentRun = false;

    state = state.copyWith(
      missionRunning: true,
      missionElapsedSeconds: 0,
      gpsRunnerActive: true,
      recordingSegmentCount: 0,
      lastGuardMessage: null,
    );

    await _applyPolicyLeversToRunner(
      escalate: false,
      respectManualSyncPause: true,
    );

    _syncQueue.setSyncPaused(state.syncDeferred);
    _syncQueue.start(
      missionId: _activeRunId,
      networkProvider: () => state.latestSample.networkType,
      isChargingProvider: () => state.latestSample.isCharging,
    );

    String? recorderErr;
    if (recordVideo) {
      final privDir = await _bridge.getAppPrivateDir();
      final initProfile = mapTierToVideoProfile(
        tier: state.policyPlan.selectedLevers.isEmpty
            ? ComfortTier.l0None
            : state.policyPlan.selectedLevers.last.tier,
        comfortFloor: state.contract.constraints.minVideoResolution,
      );
      recorderErr = await _recorder.startMissionRecording(
        missionId: _activeRunId,
        privateDir: privDir,
        initialProfile: initProfile,
      );
      state = state.copyWith(
        cameraRunnerActive: recorderErr == null,
        recordingQualityLabel: initProfile.label,
      );
    }

    _missionTimer?.cancel();
    _missionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(
        missionElapsedSeconds: state.missionElapsedSeconds + 1,
      );
      _syncQueueStateToUi();
    });

    return recorderErr;
  }

  Future<MissionReceipt> stopMissionRunner({
    bool triggeredByGuard = false,
  }) async {
    _missionTimer?.cancel();
    await _bridge.setKeepScreenOn(false);
    final segments = await _recorder.stopMissionRecording(
      deleteFiles:
          triggeredByGuard ? false : state.deleteRecordingsAfterMission,
    );
    await _syncQueue.stop(
      networkType: state.latestSample.networkType,
      isCharging: state.latestSample.isCharging,
      allowFlush: !triggeredByGuard ||
          state.latestSample.isCharging ||
          state.latestSample.networkType == NetworkKind.wifi,
    );
    await _bridge.resetAppBrightness();

    final receipt = _buildAndPersistReceipt(
      title: state.contract.title,
      segments: segments,
      triggeredByGuard: triggeredByGuard,
    );

    _syncQueue.setSyncPaused(_manualSyncDeferred);
    state = state.copyWith(
      missionRunning: false,
      gpsRunnerActive: false,
      cameraRunnerActive: false,
      cameraPreviewPaused: false,
      syncDeferred: _manualSyncDeferred,
      gpsDistanceFilterMeters: 0,
      activeBrightness: 0.78,
      videoPreset: VideoResolutionPreset.p1080,
    );
    _syncQueueStateToUi();
    return receipt;
  }

  Future<String?> startExperimentRun() async {
    final airplaneOn =
        state.demoTraceMode ? false : await _bridge.isAirplaneModeOn();
    final check = _computePreflight(state.latestSample, airplaneOn);
    state = state.copyWith(preflight: check);
    if (!check.allPassed) {
      return 'Pre-flight protocol failed. Resolve highlighted items first.';
    }

    _activeRunStart = DateTime.now();
    _activeRunId = 'exp_${_activeRunStart!.millisecondsSinceEpoch}';
    _activeExperimentSamples.clear();
    _activeComfortSamples.clear();
    _activeLeverLogs.clear();
    _guardTriggeredForCurrentRun = false;
    _manualSyncDeferred = false;
    _activeBaselineBrightness = 0.70;

    await _bridge.setKeepScreenOn(true);
    await _bridge.setAppBrightness(_activeBaselineBrightness);

    _activeExperimentSamples.add(
      ExperimentSamplePoint(
        timestamp: state.latestSample.timestamp,
        soc: state.latestSample.batteryLevel,
        voltageMv: state.latestSample.voltageMv,
        powerMw: state.latestSample.filteredPowerMw,
        tempC: state.latestSample.temperatureC,
        chargeCounterUah: state.latestSample.chargeCounterUah,
        energyCounterNwh: state.latestSample.energyCounterNwh,
      ),
    );

    state = state.copyWith(
      experimentRunning: true,
      experimentElapsedSeconds: 0,
      gpsRunnerActive: true,
      syncDeferred: false,
      activeBrightness: _activeBaselineBrightness,
    );

    if (state.selectedExperimentArm == ExperimentArm.armBBatteryTwin) {
      await _applyPolicyLeversToRunner(
        escalate: false,
        baselineBrightness: _activeBaselineBrightness,
      );
    }

    _syncQueue.setSyncPaused(
      state.selectedExperimentArm == ExperimentArm.armBBatteryTwin &&
          state.syncDeferred,
    );
    _syncQueue.start(
      missionId: _activeRunId,
      networkProvider: () => state.latestSample.networkType,
      isChargingProvider: () => state.latestSample.isCharging,
    );

    final privDir = await _bridge.getAppPrivateDir();
    final vProf = mapTierToVideoProfile(
      tier: state.selectedExperimentArm == ExperimentArm.armBBatteryTwin
          ? ComfortTier.l2Moderate
          : ComfortTier.l0None,
      comfortFloor: state.contract.constraints.minVideoResolution,
    );
    await _recorder.startMissionRecording(
      missionId: _activeRunId,
      privateDir: privDir,
      initialProfile: vProf,
    );

    _experimentTimer?.cancel();
    _experimentTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final nextSec = state.experimentElapsedSeconds + 1;
      state = state.copyWith(experimentElapsedSeconds: nextSec);
      if (nextSec >= state.experimentDurationMinutes * 60) {
        await stopExperimentRun();
      }
    });

    return null;
  }

  Future<ExperimentRunSummary?> stopExperimentRun() async {
    _experimentTimer?.cancel();
    await _bridge.setKeepScreenOn(false);
    await _bridge.resetAppBrightness();
    final segments = await _recorder.stopMissionRecording(
      deleteFiles: state.deleteRecordingsAfterMission,
    );
    await _syncQueue.stop(
      networkType: state.latestSample.networkType,
      isCharging: state.latestSample.isCharging,
    );

    if (_activeExperimentSamples.length < 2) {
      _activeExperimentSamples.add(
        ExperimentSamplePoint(
          timestamp: DateTime.now(),
          soc: state.latestSample.batteryLevel,
          voltageMv: state.latestSample.voltageMv,
          powerMw: state.latestSample.filteredPowerMw,
          tempC: state.latestSample.temperatureC,
          chargeCounterUah: state.latestSample.chargeCounterUah,
          energyCounterNwh: state.latestSample.energyCounterNwh,
        ),
      );
    }

    final summary = ExperimentRunner.summarizeRun(
      runId: _activeRunId,
      arm: state.selectedExperimentArm,
      durationMinutes: (state.experimentElapsedSeconds / 60.0).ceil().clamp(1, 60),
      samples: _activeExperimentSamples,
      comfortSamples: _activeComfortSamples,
      predictedEndSoc: state.selectedExperimentArm == ExperimentArm.armBBatteryTwin
          ? state.policyPlan.optimizedForecast.medianEndSoc
          : state.policyPlan.baselineForecast.medianEndSoc,
      networkType: state.latestSample.networkType,
      baselineBrightness: _activeBaselineBrightness,
      packEnergyWh: state.fingerprint.totalEnergyWh,
    );

    try {
      await TwinDatabase.instance.insertExperimentRun(summary.toDbMap());
    } catch (_) {}

    final updatedRuns = [summary, ...state.experimentRuns];
    final updatedStats = ExperimentRunner.computeComparisonStats(updatedRuns);

    _buildAndPersistReceipt(
      title: 'A/B ${summary.arm.label}',
      segments: segments,
      triggeredByGuard: false,
      overrideMeasuredMwh: summary.energyMwh,
    );

    state = state.copyWith(
      experimentRunning: false,
      gpsRunnerActive: false,
      cameraRunnerActive: false,
      experimentRuns: updatedRuns,
      experimentStats: updatedStats,
      selectedExperimentArm: updatedStats.suggestedNextArm,
    );
    return summary;
  }

  /// WP-8: Executes ordered Shutdown Guard actions (real or via Test Guard button).
  Future<MissionReceipt> triggerShutdownGuard({String? reason}) async {
    await _bridge.requestNotificationPermission();
    _guardTriggeredForCurrentRun = true;
    late MissionReceipt savedReceipt;
    List<VideoSegmentRecord> finalizedSegments = [];

    await ShutdownGuard.executeOrderedProtection(
      networkType: state.latestSample.networkType,
      isCharging: state.latestSample.isCharging,
      stopAndFinalizeVideo: () async {
        finalizedSegments = await _recorder.stopMissionRecording(
          deleteFiles: false,
        );
      },
      flushSyncQueue: () async {
        await _syncQueue.flushPending(networkType: state.latestSample.networkType);
      },
      persistSyncQueue: () async {
        await _syncQueue.persistPendingWithoutNetwork();
      },
      writeMissionReceipt: () async {
        savedReceipt = _buildAndPersistReceipt(
          title: state.missionRunning ? state.contract.title : 'Shutdown Guard Test',
          segments: finalizedSegments,
          triggeredByGuard: true,
        );
      },
      dropToL4SurvivalTier: () async {
        await _bridge.setAppBrightness(state.contract.constraints.minBrightness);
        state = state.copyWith(
          activeBrightness: state.contract.constraints.minBrightness,
          gpsDistanceFilterMeters: 40,
          videoPreset: VideoResolutionPreset.p720,
          cameraPreviewPaused: true,
          syncDeferred: true,
          cameraRunnerActive: false,
        );
      },
      showCalmNotification: () async {
        await _bridge.showGuardNotification(
          title: 'BatteryTwin Shutdown Guard',
          body: reason ??
              'The phone approached shutdown cutoff — your recording and receipt are saved.',
        );
      },
    );

    _missionTimer?.cancel();
    _experimentTimer?.cancel();
    await _syncQueue.stopProducerOnly();
    await _bridge.setKeepScreenOn(false);
    final recErr = _recorder.lastError;
    state = state.copyWith(
      missionRunning: false,
      experimentRunning: false,
      gpsRunnerActive: false,
      lastGuardMessage: recErr != null
          ? 'Shutdown Guard saved ${finalizedSegments.length} segment(s) & receipt (note: $recErr).'
          : 'Shutdown Guard saved ${finalizedSegments.length} video segment(s) & Mission Receipt.',
    );
    _syncQueueStateToUi();
    return savedReceipt;
  }

  MissionReceipt _buildAndPersistReceipt({
    required String title,
    required List<VideoSegmentRecord> segments,
    required bool triggeredByGuard,
    double? overrideMeasuredMwh,
  }) {
    final start = _activeRunStart ?? DateTime.now().subtract(const Duration(minutes: 5));
    final end = DateTime.now();
    final hours = (end.difference(start).inSeconds / 3600.0).clamp(0.01, 24.0);
    final measuredMwh =
        overrideMeasuredMwh ?? (state.latestSample.filteredPowerMw * hours);

    final predWorkload = ActiveWorkloadState(
      screenOn: true,
      brightness: 0.78,
      cpuLoad: 0.55,
      gpsActive: true,
      gpsHighAccuracy: true,
      cameraActive: segments.isNotEmpty || state.cameraRunnerActive,
      cameraPreviewPaused: false,
      videoRecording: segments.isNotEmpty,
      videoResolution: VideoResolutionPreset.p1080,
      networkType: state.latestSample.networkType,
      audioActive: false,
      hotspotActive: false,
      temperatureC: state.latestSample.temperatureC,
    );

    final actWorkload = predWorkload.copyWith(
      brightness: state.activeBrightness,
      gpsHighAccuracy: state.gpsDistanceFilterMeters == 0,
      videoResolution: state.videoPreset,
      syncDeferred: state.syncDeferred,
    );

    final receipt = MissionReceipt.buildFromRun(
      id: _activeRunId.isNotEmpty
          ? _activeRunId
          : 'rcpt_${end.millisecondsSinceEpoch}',
      title: title,
      startedAt: start,
      endedAt: end,
      fp: state.fingerprint,
      predictedWorkload: predWorkload,
      actualWorkload: actWorkload,
      measuredTotalMwh: measuredMwh,
      appliedLevers: List<AppliedLeverLog>.from(_activeLeverLogs),
      minutesGainedVsBaseline: state.policyPlan.totalMinutesGained,
      videoSegments: segments,
      syncJobs: _syncQueue.allJobs,
      triggeredByShutdownGuard: triggeredByGuard,
    );

    try {
      TwinDatabase.instance.insertMissionReceipt(receipt.toDbMap());
    } catch (_) {}

    final updated = [receipt, ...state.missionReceipts];
    if (updated.length > 20) updated.removeLast();
    state = state.copyWith(missionReceipts: updated);
    return receipt;
  }

  Future<void> _applyPolicyLeversToRunner({
    required bool escalate,
    double baselineBrightness = 0.78,
    bool respectManualSyncPause = false,
  }) async {
    var brightness = baselineBrightness;
    var gpsDist = 0;
    var videoPreset = VideoResolutionPreset.p1080;
    var previewPaused = false;
    var syncDeferred = respectManualSyncPause && _manualSyncDeferred;
    var highestTier = ComfortTier.l0None;

    for (final lever in state.policyPlan.selectedLevers) {
      if (lever.tier.index > highestTier.index) {
        highestTier = lever.tier;
      }
      _activeLeverLogs.add(
        AppliedLeverLog(
          timestamp: DateTime.now(),
          title: lever.title,
          tierCode: lever.tier.code,
          minutesGained: lever.minutesGained,
        ),
      );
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
      highestTier = ComfortTier.l3Strong;
    }

    await _bridge.setAppBrightness(brightness);
    _syncQueue.setSyncPaused(syncDeferred);

    final nextProfile = mapTierToVideoProfile(
      tier: highestTier,
      comfortFloor: state.contract.constraints.minVideoResolution,
    );
    if (_recorder.isRecording) {
      await _recorder.switchQualityOnLeverChange(nextProfile);
    }

    state = state.copyWith(
      activeBrightness: brightness,
      gpsDistanceFilterMeters: gpsDist,
      videoPreset: videoPreset,
      cameraPreviewPaused: previewPaused,
      syncDeferred: syncDeferred,
      recordingQualityLabel: nextProfile.label,
    );
  }

  void _syncQueueStateToUi() {
    state = state.copyWith(
      syncQueueDepth: _syncQueue.queueDepth,
      syncOldestAgeSeconds: _syncQueue.oldestJobAge.inSeconds,
      syncCompletedCount: _syncQueue.completedCount,
    );
  }

  Future<void> openUsageAccessSettings() async {
    await _bridge.openUsageSettings();
    _lastUsagePoll = null;
  }

  Future<void> openBatterySaverSettings() => _bridge.openBatterySaverSettings();
  Future<void> openNetworkSettings() => _bridge.openNetworkSettings();

  void _recomputeForecasts({required bool debounced}) {
    final startSoc = state.effectiveStartingSoc;
    final usedHw = state.demoTraceMode ||
        state.latestSample.powerSource == PowerMeasurementSource.hardwareCurrent;
    final driftMult = state.surpriseDriftInjected ? 1.24 : 1.0;

    final chargerDist = state.useLearnedCharger ? state.chargerDistribution : null;

    final input = ForecastInput(
      startingSoc: startSoc,
      contract: state.contract,
      fingerprint: state.fingerprint,
      networkType: state.latestSample.networkType,
      ambientTempC: state.latestSample.temperatureC,
      usedHardwareCurrent: usedHw,
      extraDriftMultiplier: driftMult,
      traceSamples: state.recentSamples,
      fullRollouts: 800,
      chargerDistribution: chargerDist,
    );

    state = state.copyWith(isForecastUpdating: true);
    _forecastCoordinator.schedule(
      input: input,
      immediate: !debounced,
      onResult: (bundle) {
        state = state.copyWith(
          policyPlan: bundle.plan,
          benchmarkReport: bundle.benchmark,
          isForecastUpdating: false,
        );
      },
    );
  }
}
