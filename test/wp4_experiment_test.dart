import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/experiment_protocol.dart';
import 'package:batterytwin/core/twin/experiment_runner.dart';
import 'package:flutter_test/flutter_test.dart';

TelemetrySample _sample({
  int level = 50,
  bool charging = false,
  bool powerSave = false,
  double temp = 31.0,
  NetworkKind net = NetworkKind.cellular4g,
}) {
  return TelemetrySample(
    timestamp: DateTime(2026, 12, 5, 12, 0),
    batteryLevel: level,
    voltageMv: 3850,
    temperatureC: temp,
    isCharging: charging,
    isPowerSaveMode: powerSave,
    screenBrightness: 0.7,
    isScreenOn: true,
    networkType: net,
    isGpsActive: false,
    isCameraActive: false,
    cpuLoadEstimate: 0.3,
    filteredPowerMw: 1500,
    powerSource: PowerMeasurementSource.hardwareCurrent,
  );
}

void main() {
  test('WP-4 pre-flight checklist blocks when phone is charging or conditions diverge', () {
    final blockedCharging = ExperimentProtocol.evaluatePreflight(
      liveSample: _sample(charging: true),
      airplaneModeOn: false,
      userConfirmedNoHeavyApps: true,
    );
    expect(blockedCharging.allPassed, isFalse);

    final blockedSocMismatch = ExperimentProtocol.evaluatePreflight(
      liveSample: _sample(level: 60),
      airplaneModeOn: false,
      userConfirmedNoHeavyApps: true,
      previousOtherArmStartSoc: 50,
    );
    expect(blockedSocMismatch.allPassed, isFalse);

    final valid = ExperimentProtocol.evaluatePreflight(
      liveSample: _sample(level: 51, temp: 32.0, net: NetworkKind.cellular4g),
      airplaneModeOn: false,
      userConfirmedNoHeavyApps: true,
      previousOtherArmStartSoc: 50,
      previousOtherArmTempC: 31.0,
      previousOtherArmNetwork: NetworkKind.cellular4g,
    );
    expect(valid.allPassed, isTrue);
  });

  test('WP-4 ComfortScore is clipped to [0, 1] and time-weighted', () {
    final full = ExperimentProtocol.computeComfortScore(const [
      ComfortSample(
        durationSeconds: 60,
        brightness: 0.7,
        baselineBrightnessB0: 0.7,
        videoRank: 1.0,
        baselineVideoRank: 1.0,
        gpsRateHz: 1.0,
        baselineGpsRateHz: 1.0,
      ),
    ]);
    expect(full, 1.0);

    final dimmed = ExperimentProtocol.computeComfortScore(const [
      ComfortSample(
        durationSeconds: 60,
        brightness: 0.35,
        baselineBrightnessB0: 0.7,
        videoRank: 0.65,
        baselineVideoRank: 1.0,
        gpsRateHz: 0.5,
        baselineGpsRateHz: 1.0,
      ),
    ]);
    expect(dimmed, inInclusiveRange(0.5, 0.6));
  });

  test('WP-4 ExperimentRunner computes coulomb-counter energy, fallback warning, and mean±SD stats', () {
    final t0 = DateTime(2026, 12, 5, 12, 0);
    final armARun = ExperimentRunner.summarizeRun(
      runId: 'run_a1',
      arm: ExperimentArm.armAUnmanaged,
      durationMinutes: 20,
      samples: [
        ExperimentSamplePoint(
          timestamp: t0,
          soc: 60,
          voltageMv: 3900,
          powerMw: 2900,
          tempC: 32.0,
          chargeCounterUah: 2700000,
        ),
        ExperimentSamplePoint(
          timestamp: t0.add(const Duration(minutes: 20)),
          soc: 54,
          voltageMv: 3860,
          powerMw: 3000,
          tempC: 35.0,
          chargeCounterUah: 2450000,
        ),
      ],
      comfortSamples: const [],
      predictedEndSoc: 54.0,
      networkType: NetworkKind.cellular4g,
      baselineBrightness: 0.7,
    );

    expect(armARun.usedCoulombCounter, isTrue);
    expect(armARun.levelFallbackWarning, isFalse);
    // 250 mAh * 3.88 V = 970 mWh
    expect(armARun.energyMwh, closeTo(970.0, 2.0));

    final armBRun = ExperimentRunner.summarizeRun(
      runId: 'run_b1',
      arm: ExperimentArm.armBBatteryTwin,
      durationMinutes: 20,
      samples: [
        ExperimentSamplePoint(
          timestamp: t0,
          soc: 60,
          voltageMv: 3900,
          powerMw: 2200,
          tempC: 32.0,
        ),
        ExperimentSamplePoint(
          timestamp: t0.add(const Duration(minutes: 20)),
          soc: 56,
          voltageMv: 3880,
          powerMw: 2200,
          tempC: 33.5,
        ),
      ],
      comfortSamples: const [],
      predictedEndSoc: 56.0,
      networkType: NetworkKind.cellular4g,
      baselineBrightness: 0.7,
    );

    expect(armBRun.usedCoulombCounter, isFalse);
    expect(armBRun.levelFallbackWarning, isTrue);

    final stats = ExperimentRunner.computeComparisonStats([armARun, armBRun]);
    expect(stats.isPreliminary, isTrue);
    expect(stats.percentEnergySaved, greaterThan(0.0));
  });
}
