import 'dart:convert';

import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import '../twin/power_model.dart';
import '../twin/sync_queue.dart';
import '../twin/video_recorder_service.dart';

class ComponentEnergyItem {
  const ComponentEnergyItem({
    required this.componentName,
    required this.predictedMwh,
    required this.modelledActualMwh,
  });

  final String componentName;
  final double predictedMwh;
  final double modelledActualMwh;

  Map<String, Object?> toJson() => {
        'componentName': componentName,
        'predictedMwh': predictedMwh,
        'modelledActualMwh': modelledActualMwh,
      };

  factory ComponentEnergyItem.fromJson(Map<String, dynamic> map) {
    return ComponentEnergyItem(
      componentName: map['componentName'] as String? ?? 'Unknown',
      predictedMwh: (map['predictedMwh'] as num?)?.toDouble() ?? 0.0,
      modelledActualMwh: (map['modelledActualMwh'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AppliedLeverLog {
  const AppliedLeverLog({
    required this.timestamp,
    required this.title,
    required this.tierCode,
    required this.minutesGained,
  });

  final DateTime timestamp;
  final String title;
  final String tierCode;
  final double minutesGained;

  Map<String, Object?> toJson() => {
        'timestampMs': timestamp.millisecondsSinceEpoch,
        'title': title,
        'tierCode': tierCode,
        'minutesGained': minutesGained,
      };

  factory AppliedLeverLog.fromJson(Map<String, dynamic> map) {
    return AppliedLeverLog(
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestampMs'] as num?)?.toInt() ?? 0,
      ),
      title: map['title'] as String? ?? '',
      tierCode: map['tierCode'] as String? ?? 'L1',
      minutesGained: (map['minutesGained'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class MissionReceipt {
  const MissionReceipt({
    required this.id,
    required this.title,
    required this.startedAt,
    required this.endedAt,
    required this.durationMinutes,
    required this.components,
    required this.totalPredictedMwh,
    required this.measuredTotalMwh,
    required this.residualMwh,
    required this.totalErrorPercent,
    required this.appliedLevers,
    required this.minutesGainedVsBaseline,
    required this.videoSegmentsSummary,
    required this.syncCompletedCount,
    required this.syncPersistedCount,
    required this.syncTotalBytes,
    required this.syncAvgDelaySeconds,
    required this.triggeredByShutdownGuard,
  });

  final String id;
  final String title;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationMinutes;
  final List<ComponentEnergyItem> components;
  final double totalPredictedMwh;
  final double measuredTotalMwh;
  final double residualMwh;
  final double totalErrorPercent;
  final List<AppliedLeverLog> appliedLevers;
  final double minutesGainedVsBaseline;
  final List<Map<String, Object?>> videoSegmentsSummary;
  final int syncCompletedCount;
  final int syncPersistedCount;
  final int syncTotalBytes;
  final double syncAvgDelaySeconds;
  final bool triggeredByShutdownGuard;

  static MissionReceipt buildFromRun({
    required String id,
    required String title,
    required DateTime startedAt,
    required DateTime endedAt,
    required PowerFingerprint fp,
    required ActiveWorkloadState predictedWorkload,
    required ActiveWorkloadState actualWorkload,
    required double measuredTotalMwh,
    required List<AppliedLeverLog> appliedLevers,
    required double minutesGainedVsBaseline,
    required List<VideoSegmentRecord> videoSegments,
    required List<SyncJobRecord> syncJobs,
    bool triggeredByShutdownGuard = false,
  }) {
    final hours = (endedAt.difference(startedAt).inSeconds / 3600.0).clamp(0.01, 24.0);
    final durMin = endedAt.difference(startedAt).inMinutes.clamp(1, 1440);

    List<ComponentEnergyItem> buildComponents() {
      double predScreen = predictedWorkload.screenOn
          ? (fp.screenBaseMw + fp.screenMaxBrightnessMw * predictedWorkload.brightness) * hours
          : 0.0;
      double actScreen = actualWorkload.screenOn
          ? (fp.screenBaseMw + fp.screenMaxBrightnessMw * actualWorkload.brightness) * hours
          : 0.0;

      double predCpu = fp.cpuActiveMw * predictedWorkload.cpuLoad * hours;
      double actCpu = fp.cpuActiveMw * actualWorkload.cpuLoad * hours;

      double predGps = predictedWorkload.gpsActive
          ? (predictedWorkload.gpsHighAccuracy ? fp.gpsHighFreqMw : fp.gpsRelaxedMw) * hours
          : 0.0;
      double actGps = actualWorkload.gpsActive
          ? (actualWorkload.gpsHighAccuracy ? fp.gpsHighFreqMw : fp.gpsRelaxedMw) * hours
          : 0.0;

      double predCam = predictedWorkload.cameraActive ? fp.video1080pMw * hours : 0.0;
      double actCam = actualWorkload.cameraActive ? fp.video1080pMw * hours : 0.0;

      double netBase(NetworkKind n) => switch (n) {
            NetworkKind.wifi => fp.networkWifiMw,
            NetworkKind.cellular4g => fp.network4gMw,
            NetworkKind.cellular5g => fp.network5gMw,
            NetworkKind.offline => 0.0,
          };
      double predNet = netBase(predictedWorkload.networkType) * hours;
      double actNet = netBase(actualWorkload.networkType) *
          (actualWorkload.syncDeferred ? 0.72 : 1.0) *
          hours;

      double baseMwh = fp.baselineIdleMw * hours;

      return [
        ComponentEnergyItem(
          componentName: 'Screen',
          predictedMwh: predScreen,
          modelledActualMwh: actScreen,
        ),
        ComponentEnergyItem(
          componentName: 'CPU',
          predictedMwh: predCpu,
          modelledActualMwh: actCpu,
        ),
        ComponentEnergyItem(
          componentName: 'GPS',
          predictedMwh: predGps,
          modelledActualMwh: actGps,
        ),
        ComponentEnergyItem(
          componentName: 'Camera / Video',
          predictedMwh: predCam,
          modelledActualMwh: actCam,
        ),
        ComponentEnergyItem(
          componentName: 'Network',
          predictedMwh: predNet,
          modelledActualMwh: actNet,
        ),
        ComponentEnergyItem(
          componentName: 'Baseline',
          predictedMwh: baseMwh,
          modelledActualMwh: baseMwh,
        ),
      ];
    }

    final components = buildComponents();
    final totalPred = components.fold<double>(0.0, (s, c) => s + c.predictedMwh);
    final totalModelledAct =
        components.fold<double>(0.0, (s, c) => s + c.modelledActualMwh);
    final residual = measuredTotalMwh - totalModelledAct;
    final errPct = measuredTotalMwh > 1.0
        ? ((totalPred - measuredTotalMwh).abs() / measuredTotalMwh) * 100.0
        : 0.0;

    final completedSync =
        syncJobs.where((j) => j.status == SyncJobStatus.completed).toList();
    final persistedSync =
        syncJobs.where((j) => j.status == SyncJobStatus.persisted).toList();
    final avgDelay = syncJobs.isEmpty
        ? 0.0
        : syncJobs.map((j) => j.delaySeconds).reduce((a, b) => a + b) /
            syncJobs.length;

    return MissionReceipt(
      id: id,
      title: title,
      startedAt: startedAt,
      endedAt: endedAt,
      durationMinutes: durMin,
      components: components,
      totalPredictedMwh: totalPred,
      measuredTotalMwh: measuredTotalMwh,
      residualMwh: residual,
      totalErrorPercent: errPct,
      appliedLevers: appliedLevers,
      minutesGainedVsBaseline: minutesGainedVsBaseline,
      videoSegmentsSummary: videoSegments.map((v) => v.toDbMap()).toList(),
      syncCompletedCount: completedSync.length,
      syncPersistedCount: persistedSync.length,
      syncTotalBytes: completedSync.fold<int>(0, (s, j) => s + j.bytes),
      syncAvgDelaySeconds: avgDelay,
      triggeredByShutdownGuard: triggeredByShutdownGuard,
    );
  }

  Map<String, Object?> toDbMap() {
    final payload = {
      'id': id,
      'title': title,
      'startedAtMs': startedAt.millisecondsSinceEpoch,
      'endedAtMs': endedAt.millisecondsSinceEpoch,
      'durationMinutes': durationMinutes,
      'components': components.map((c) => c.toJson()).toList(),
      'totalPredictedMwh': totalPredictedMwh,
      'measuredTotalMwh': measuredTotalMwh,
      'residualMwh': residualMwh,
      'totalErrorPercent': totalErrorPercent,
      'appliedLevers': appliedLevers.map((l) => l.toJson()).toList(),
      'minutesGainedVsBaseline': minutesGainedVsBaseline,
      'videoSegmentsSummary': videoSegmentsSummary,
      'syncCompletedCount': syncCompletedCount,
      'syncPersistedCount': syncPersistedCount,
      'syncTotalBytes': syncTotalBytes,
      'syncAvgDelaySeconds': syncAvgDelaySeconds,
      'triggeredByShutdownGuard': triggeredByShutdownGuard,
    };
    return {
      'id': id,
      'created_at_ms': endedAt.millisecondsSinceEpoch,
      'title': title,
      'payload_json': jsonEncode(payload),
    };
  }

  factory MissionReceipt.fromDbMap(Map<String, Object?> row) {
    final map =
        jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
    return MissionReceipt(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Mission Receipt',
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['startedAtMs'] as num?)?.toInt() ?? 0,
      ),
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['endedAtMs'] as num?)?.toInt() ?? 0,
      ),
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 1,
      components: (map['components'] as List<dynamic>? ?? const [])
          .map((e) => ComponentEnergyItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      totalPredictedMwh: (map['totalPredictedMwh'] as num?)?.toDouble() ?? 0.0,
      measuredTotalMwh: (map['measuredTotalMwh'] as num?)?.toDouble() ?? 0.0,
      residualMwh: (map['residualMwh'] as num?)?.toDouble() ?? 0.0,
      totalErrorPercent: (map['totalErrorPercent'] as num?)?.toDouble() ?? 0.0,
      appliedLevers: (map['appliedLevers'] as List<dynamic>? ?? const [])
          .map((e) => AppliedLeverLog.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      minutesGainedVsBaseline:
          (map['minutesGainedVsBaseline'] as num?)?.toDouble() ?? 0.0,
      videoSegmentsSummary:
          (map['videoSegmentsSummary'] as List<dynamic>? ?? const [])
              .map((e) => Map<String, Object?>.from(e as Map))
              .toList(),
      syncCompletedCount: (map['syncCompletedCount'] as num?)?.toInt() ?? 0,
      syncPersistedCount: (map['syncPersistedCount'] as num?)?.toInt() ?? 0,
      syncTotalBytes: (map['syncTotalBytes'] as num?)?.toInt() ?? 0,
      syncAvgDelaySeconds:
          (map['syncAvgDelaySeconds'] as num?)?.toDouble() ?? 0.0,
      triggeredByShutdownGuard:
          (map['triggeredByShutdownGuard'] as bool?) ?? false,
    );
  }
}
