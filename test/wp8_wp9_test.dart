import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/mission_receipt.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/power_model.dart';
import 'package:batterytwin/core/twin/shutdown_guard.dart';
import 'package:batterytwin/core/twin/sync_queue.dart';
import 'package:batterytwin/core/twin/video_recorder_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WP-8 ShutdownGuard triggers near cutoff and executes 5 actions in strict order', () async {
    final trig = ShutdownGuard.evaluateTrigger(
      liveSocPercent: 7.0,
      estimatedCutoffSoc: 4.5,
      liveForecast: null,
    );
    expect(trig.triggered, isTrue);

    final order = <String>[];
    final res = await ShutdownGuard.executeOrderedProtection(
      networkType: NetworkKind.cellular5g,
      isCharging: false,
      stopAndFinalizeVideo: () async => order.add('video'),
      flushSyncQueue: () async => order.add('flush'),
      persistSyncQueue: () async => order.add('persist'),
      writeMissionReceipt: () async => order.add('receipt'),
      dropToL4SurvivalTier: () async => order.add('l4'),
      showCalmNotification: () async => order.add('notify'),
    );

    expect(res.flushedSyncOverWifiOrCharge, isFalse);
    expect(order, ['video', 'persist', 'receipt', 'l4', 'notify']);

    final wifiRes = await ShutdownGuard.executeOrderedProtection(
      networkType: NetworkKind.wifi,
      isCharging: false,
      stopAndFinalizeVideo: () async {},
      flushSyncQueue: () async {},
      persistSyncQueue: () async {},
      writeMissionReceipt: () async {},
      dropToL4SurvivalTier: () async {},
      showCalmNotification: () async {},
    );
    expect(wifiRes.flushedSyncOverWifiOrCharge, isTrue);
  });

  test('WP-9 MissionReceipt computes predicted, modelled actuals, residual, and round-trips DB map', () {
    final t0 = DateTime(2026, 12, 5, 14, 0);
    final t1 = t0.add(const Duration(minutes: 20));
    final fp = GreenHubPriors.defaultPrior();

    const workload = ActiveWorkloadState(
      screenOn: true,
      brightness: 0.7,
      cpuLoad: 0.5,
      gpsActive: true,
      gpsHighAccuracy: true,
      cameraActive: true,
      cameraPreviewPaused: false,
      videoRecording: true,
      videoResolution: VideoResolutionPreset.p1080,
      networkType: NetworkKind.cellular4g,
      audioActive: false,
      hotspotActive: false,
      temperatureC: 32.0,
    );

    final receipt = MissionReceipt.buildFromRun(
      id: 'rcpt_1',
      title: 'Test Mission',
      startedAt: t0,
      endedAt: t1,
      fp: fp,
      predictedWorkload: workload,
      actualWorkload: workload.copyWith(brightness: 0.5, syncDeferred: true),
      measuredTotalMwh: 1200.0,
      appliedLevers: [
        AppliedLeverLog(
          timestamp: t0,
          title: 'Dim screen',
          tierCode: 'L2',
          minutesGained: 8.0,
        ),
      ],
      minutesGainedVsBaseline: 8.0,
      videoSegments: [
        VideoSegmentRecord(
          missionId: 'rcpt_1',
          startTime: t0,
          durationSeconds: 120,
          presetLabel: '1080p 30fps',
          fps: 30,
          videoBitrate: 6000000,
          filePath: '/tmp/seg1.mp4',
          fileSizeBytes: 512000,
          finalizedCleanly: true,
        ),
      ],
      syncJobs: [
        SyncJobRecord(
          id: 's1',
          missionId: 'rcpt_1',
          enqueueTime: t0,
          runTime: t0.add(const Duration(seconds: 60)),
          bytes: 1048576,
          networkType: NetworkKind.wifi,
          delaySeconds: 60,
          status: SyncJobStatus.completed,
        ),
      ],
      triggeredByShutdownGuard: true,
    );

    expect(receipt.components.length, 6);
    expect(receipt.syncCompletedCount, 1);
    expect(receipt.videoSegmentsSummary.length, 1);
    final restored = MissionReceipt.fromDbMap(receipt.toDbMap());
    expect(restored.id, 'rcpt_1');
    expect(restored.triggeredByShutdownGuard, isTrue);
  });
}
