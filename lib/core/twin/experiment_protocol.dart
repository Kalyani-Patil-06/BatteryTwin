import '../models/telemetry_sample.dart';

enum ExperimentArm {
  armAUnmanaged,
  armBBatteryTwin;

  String get shortCode =>
      this == ExperimentArm.armAUnmanaged ? 'Arm A' : 'Arm B';

  String get label => this == ExperimentArm.armAUnmanaged
      ? 'Arm A · Unmanaged'
      : 'Arm B · BatteryTwin';
}

class PreflightItem {
  const PreflightItem({
    required this.title,
    required this.passed,
    required this.detail,
  });

  final String title;
  final bool passed;
  final String detail;
}

class PreflightEvaluation {
  const PreflightEvaluation({
    required this.items,
    required this.allPassed,
  });

  final List<PreflightItem> items;
  final bool allPassed;
}

class ComfortSample {
  const ComfortSample({
    required this.durationSeconds,
    required this.brightness,
    required this.baselineBrightnessB0,
    required this.videoRank,
    required this.baselineVideoRank,
    required this.gpsRateHz,
    required this.baselineGpsRateHz,
  });

  final int durationSeconds;
  final double brightness;
  final double baselineBrightnessB0;
  final double videoRank;
  final double baselineVideoRank;
  final double gpsRateHz;
  final double baselineGpsRateHz;
}

class ExperimentProtocol {
  const ExperimentProtocol._();

  static const double tempToleranceC = 3.0;
  static const int socTolerancePct = 2;

  static PreflightEvaluation evaluatePreflight({
    required TelemetrySample liveSample,
    required bool airplaneModeOn,
    required bool userConfirmedNoHeavyApps,
    NetworkKind? previousOtherArmNetwork,
    double? previousOtherArmTempC,
    int? previousOtherArmStartSoc,
  }) {
    final items = <PreflightItem>[
      PreflightItem(
        title: 'Charger unplugged',
        passed: !liveSample.isCharging,
        detail: liveSample.isCharging
            ? 'Unplug USB/charger before starting'
            : 'Discharging on battery',
      ),
      PreflightItem(
        title: 'Airplane mode off',
        passed: !airplaneModeOn,
        detail: airplaneModeOn ? 'Turn off Airplane mode' : 'Radios active',
      ),
      PreflightItem(
        title: 'Same network as comparator arm',
        passed: previousOtherArmNetwork == null ||
            previousOtherArmNetwork == liveSample.networkType,
        detail: previousOtherArmNetwork == null
            ? 'Current: ${liveSample.networkType.label}'
            : 'Expected ${previousOtherArmNetwork.label}, got ${liveSample.networkType.label}',
      ),
      PreflightItem(
        title: 'Battery temperature within ±${tempToleranceC.round()} °C',
        passed: previousOtherArmTempC == null ||
            (liveSample.temperatureC - previousOtherArmTempC).abs() <=
                tempToleranceC,
        detail: previousOtherArmTempC == null
            ? 'Live: ${liveSample.temperatureC.toStringAsFixed(1)} °C'
            : 'Live ${liveSample.temperatureC.toStringAsFixed(1)} °C vs ${previousOtherArmTempC.toStringAsFixed(1)} °C (cool-down if >3 °C)',
      ),
      PreflightItem(
        title: 'Start level within ±$socTolerancePct% of comparator arm',
        passed: previousOtherArmStartSoc == null ||
            (liveSample.batteryLevel - previousOtherArmStartSoc).abs() <=
                socTolerancePct,
        detail: previousOtherArmStartSoc == null
            ? 'Current SOC: ${liveSample.batteryLevel}%'
            : 'Live ${liveSample.batteryLevel}% vs prior $previousOtherArmStartSoc%',
      ),
      PreflightItem(
        title: 'System Battery Saver off',
        passed: !liveSample.isPowerSaveMode,
        detail: liveSample.isPowerSaveMode
            ? 'Disable system Battery Saver for fair A/B'
            : 'System Battery Saver off',
      ),
      PreflightItem(
        title: 'No other heavy apps open',
        passed: userConfirmedNoHeavyApps,
        detail: userConfirmedNoHeavyApps
            ? 'Confirmed'
            : 'Tick to confirm background apps closed',
      ),
    ];

    return PreflightEvaluation(
      items: items,
      allPassed: items.every((i) => i.passed),
    );
  }

  /// Section 5.6: time-weighted average of
  /// (brightness / B0, video preset rank / baseline rank, GPS update rate / baseline rate),
  /// clipped to [0, 1].
  static double computeComfortScore(List<ComfortSample> samples) {
    if (samples.isEmpty) return 1.0;
    var weightedSum = 0.0;
    var totalSeconds = 0.0;

    for (final s in samples) {
      final dt = s.durationSeconds.toDouble();
      if (dt <= 0) continue;
      final bRatio =
          (s.brightness / (s.baselineBrightnessB0 <= 0 ? 0.7 : s.baselineBrightnessB0))
              .clamp(0.0, 1.0);
      final vRatio =
          (s.videoRank / (s.baselineVideoRank <= 0 ? 1.0 : s.baselineVideoRank))
              .clamp(0.0, 1.0);
      final gRatio =
          (s.gpsRateHz / (s.baselineGpsRateHz <= 0 ? 1.0 : s.baselineGpsRateHz))
              .clamp(0.0, 1.0);
      final stepScore = ((bRatio + vRatio + gRatio) / 3.0).clamp(0.0, 1.0);
      weightedSum += stepScore * dt;
      totalSeconds += dt;
    }

    if (totalSeconds <= 0) return 1.0;
    return (weightedSum / totalSeconds).clamp(0.0, 1.0);
  }
}
