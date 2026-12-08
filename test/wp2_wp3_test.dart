import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/lever_action.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/power_model.dart';
import 'package:batterytwin/core/twin/sync_queue.dart';
import 'package:batterytwin/core/twin/video_recorder_service.dart';
import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WP-2 maps comfort tiers to video presets while respecting 1080p floor', () {
    final strict = mapTierToVideoProfile(
      tier: ComfortTier.l4Survival,
      comfortFloor: VideoResolutionPreset.p1080,
    );
    expect(strict.resolutionPreset, ResolutionPreset.high);
    expect(strict.fps, 24);

    final relaxed = mapTierToVideoProfile(
      tier: ComfortTier.l3Strong,
      comfortFloor: VideoResolutionPreset.p720,
    );
    expect(relaxed.resolutionPreset, ResolutionPreset.medium);
  });

  test('WP-3 DeferredSyncQueue holds jobs when paused and flushes on Wi-Fi, charging, safetyCap, or mission end', () async {
    var now = DateTime(2026, 12, 5, 10, 0);
    var fetchedCount = 0;

    final queue = DeferredSyncQueue(
      clock: () => now,
      safetyCap: const Duration(minutes: 15),
      fetcher: (_) async {
        fetchedCount++;
        return 1048576;
      },
    );

    queue.setSyncPaused(true);

    // 1. Queued on cellular while paused -> zero transfers
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.cellular4g,
      isCharging: false,
    );
    expect(queue.queueDepth, 1);
    expect(fetchedCount, 0);

    // 2. Transitions to Wi-Fi after queuing on cellular -> flushes!
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.wifi,
      isCharging: false,
    );
    expect(queue.queueDepth, 0);
    expect(fetchedCount, 2);

    // 3. Re-queue on cellular while paused, test 15-min safety cap
    now = now.add(const Duration(minutes: 2));
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.cellular5g,
      isCharging: false,
    );
    expect(queue.queueDepth, 1);
    now = now.add(const Duration(minutes: 16));
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.cellular5g,
      isCharging: false,
    );
    expect(queue.queueDepth, 0);
    expect(fetchedCount, 4);

    // 4. Charging triggers flush
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.cellular4g,
      isCharging: false,
    );
    expect(queue.queueDepth, 1);
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.cellular4g,
      isCharging: true,
    );
    expect(queue.queueDepth, 0);
    expect(fetchedCount, 6);
  });

  test('WP-3 Loopback server serves synthetic 1MB payload locally even in offline mode', () async {
    final queue = DeferredSyncQueue(useLoopback: true);
    queue.setSyncPaused(false);
    await queue.enqueueAndEvaluate(
      networkType: NetworkKind.offline,
      isCharging: false,
    );
    expect(queue.completedCount, 1);
    expect(queue.totalBytesTransferred, 1048576);
    await queue.stop(networkType: NetworkKind.offline, isCharging: false);
  });

  test('WP-3 PowerModel network term responds to activeSyncTransfer vs syncDeferred', () {
    final fp = GreenHubPriors.defaultPrior();
    const base = ActiveWorkloadState(
      screenOn: true,
      brightness: 0.7,
      cpuLoad: 0.4,
      gpsActive: false,
      gpsHighAccuracy: false,
      cameraActive: false,
      cameraPreviewPaused: false,
      videoRecording: false,
      videoResolution: VideoResolutionPreset.p1080,
      networkType: NetworkKind.cellular5g,
      audioActive: false,
      hotspotActive: false,
      temperatureC: 32.0,
    );

    final activePower = PowerModel.predictPowerMw(
      fp,
      base.copyWith(activeSyncTransfer: true),
    );
    final deferredPower = PowerModel.predictPowerMw(
      fp,
      base.copyWith(syncDeferred: true),
    );
    expect(activePower, greaterThan(deferredPower));
  });
}
