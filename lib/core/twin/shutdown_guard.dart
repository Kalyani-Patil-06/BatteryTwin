import '../models/forecast_result.dart';
import '../models/telemetry_sample.dart';

class ShutdownGuardTrigger {
  const ShutdownGuardTrigger({
    required this.triggered,
    required this.reason,
  });

  final bool triggered;
  final String reason;
}

class ShutdownGuardExecutionResult {
  const ShutdownGuardExecutionResult({
    required this.executedSteps,
    required this.flushedSyncOverWifiOrCharge,
  });

  final List<String> executedSteps;
  final bool flushedSyncOverWifiOrCharge;
}

class ShutdownGuard {
  const ShutdownGuard._();

  static const double defaultMarginPct = 3.0;
  static const double defaultTenMinRiskThreshold = 0.40;

  /// Triggers when live SOC <= cutoff + margin OR P(shutdown within 10 min) >= threshold.
  static ShutdownGuardTrigger evaluateTrigger({
    required double liveSocPercent,
    required double estimatedCutoffSoc,
    required ForecastResult? liveForecast,
    double marginPct = defaultMarginPct,
    double tenMinRiskThreshold = defaultTenMinRiskThreshold,
  }) {
    if (liveSocPercent <= estimatedCutoffSoc + marginPct) {
      return ShutdownGuardTrigger(
        triggered: true,
        reason:
            'SOC ${liveSocPercent.toStringAsFixed(0)}% is within ${marginPct.toStringAsFixed(0)}% of shutdown cutoff (${estimatedCutoffSoc.toStringAsFixed(1)}%).',
      );
    }

    if (liveForecast != null && liveForecast.timeline.isNotEmpty) {
      final at10Min = liveForecast.timeline.firstWhere(
        (pt) => pt.minute >= 10,
        orElse: () => liveForecast.timeline.last,
      );
      if (at10Min.p10 <= estimatedCutoffSoc &&
          (1.0 - liveForecast.successProbability) >= tenMinRiskThreshold) {
        return const ShutdownGuardTrigger(
          triggered: true,
          reason: 'Projected 10-minute shutdown risk exceeded threshold.',
        );
      }
    }

    return const ShutdownGuardTrigger(
      triggered: false,
      reason: 'Battery safely above shutdown guard zone.',
    );
  }

  /// Executes WP-8 actions in strict required order:
  /// (1) stop and finalise current video segment cleanly;
  /// (2) flush sync queue ONLY if on Wi-Fi or charging, else persist it;
  /// (3) write Mission Receipt;
  /// (4) drop to most aggressive comfort tier (L4);
  /// (5) show clear, calm notification.
  static Future<ShutdownGuardExecutionResult> executeOrderedProtection({
    required NetworkKind networkType,
    required bool isCharging,
    required Future<void> Function() stopAndFinalizeVideo,
    required Future<void> Function() flushSyncQueue,
    required Future<void> Function() persistSyncQueue,
    required Future<void> Function() writeMissionReceipt,
    required Future<void> Function() dropToL4SurvivalTier,
    required Future<void> Function() showCalmNotification,
  }) async {
    final steps = <String>[];

    // 1. Finalize active video segment cleanly
    await stopAndFinalizeVideo();
    steps.add('1_video_finalized');

    // 2. Conditional sync flush or persist
    final canFlush = isCharging || networkType == NetworkKind.wifi;
    if (canFlush) {
      await flushSyncQueue();
      steps.add('2_sync_flushed');
    } else {
      await persistSyncQueue();
      steps.add('2_sync_persisted');
    }

    // 3. Write Mission Receipt
    await writeMissionReceipt();
    steps.add('3_receipt_written');

    // 4. Drop to L4 comfort tier
    await dropToL4SurvivalTier();
    steps.add('4_l4_tier_applied');

    // 5. Show calm notification
    await showCalmNotification();
    steps.add('5_notification_shown');

    return ShutdownGuardExecutionResult(
      executedSteps: steps,
      flushedSyncOverWifiOrCharge: canFlush,
    );
  }
}
