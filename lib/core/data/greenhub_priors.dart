import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';

/// Baked-in component power priors informed by GreenHub/PowerTutor literature
/// (in milliwatts, nominal 3.85V smartphone profile).
class GreenHubPriors {
  const GreenHubPriors._();

  static PowerFingerprint defaultPrior({DateTime? now}) {
    return PowerFingerprint(
      baselineIdleMw: 145.0,
      screenBaseMw: 290.0,
      screenMaxBrightnessMw: 940.0,
      cpuActiveMw: 860.0,
      gpsHighFreqMw: 430.0,
      gpsRelaxedMw: 165.0,
      cameraPreviewMw: 1180.0,
      video720pMw: 1580.0,
      video1080pMw: 2180.0,
      video4kMw: 3150.0,
      networkWifiMw: 185.0,
      network4gMw: 520.0,
      network5gMw: 930.0,
      audioPlaybackMw: 210.0,
      hotspotMw: 1080.0,
      interactionNav5gBrightMw: 260.0,
      thermalSlopePerDegC: 38.0,
      batteryCapacityMah: 4500.0,
      nominalVoltageMv: 3850.0,
      shutdownCutoffSoc: 4.5,
      calibrationSamples: 0,
      preCalibrationMaePct: 4.6,
      postCalibrationMaePct: 4.6,
      sourceLabel: 'GreenHub Prior',
      lastCalibratedAt: now ?? DateTime.now(),
    );
  }

  /// Realistic synthetic telemetry trace for USB-plugged or demo replay mode.
  static List<TelemetrySample> generateDemoTrace({
    int startingSoc = 38,
    int minutes = 25,
  }) {
    final now = DateTime.now();
    final samples = <TelemetrySample>[];
    var soc = startingSoc.toDouble();

    for (var m = 0; m < minutes; m++) {
      final isNav = m < 12;
      final isCam = m >= 12 && m < 18;
      final isVideo = m >= 18;
      final net = (m >= 8 && m < 20)
          ? NetworkKind.cellular5g
          : NetworkKind.cellular4g;
      final brightness = isNav ? 0.85 : 0.78;
      final temp = 31.0 + (m * 0.28);

      final rawMw = isNav
          ? (net == NetworkKind.cellular5g ? 2950.0 : 2450.0)
          : isCam
              ? 3150.0
              : (isVideo ? 3850.0 : 1200.0);

      final voltage = (3890 - (100 - soc) * 4.5 - (rawMw / 400.0)).round();
      final currentMa = (rawMw * 1000.0) / voltage;
      // 1-minute step drain across 17.3 Wh pack
      soc = (soc - (rawMw / 17325.0) * (100.0 / 60.0)).clamp(1.0, 100.0);

      samples.add(
        TelemetrySample(
          timestamp: now.subtract(Duration(minutes: minutes - m)),
          batteryLevel: soc.round(),
          voltageMv: voltage,
          currentMa: currentMa,
          averageCurrentMa: currentMa * 0.98,
          chargeCounterUah: (soc / 100.0 * 4500000).round(),
          energyCounterNwh: (soc / 100.0 * 17325000000).round(),
          temperatureC: temp,
          isCharging: false,
          isPowerSaveMode: soc <= 20,
          screenBrightness: brightness,
          isScreenOn: true,
          networkType: net,
          isGpsActive: isNav || isCam,
          isCameraActive: isCam || isVideo,
          cpuLoadEstimate: isVideo ? 0.78 : (isCam ? 0.62 : 0.48),
          filteredPowerMw: rawMw,
          powerSource: PowerMeasurementSource.simulatedTrace,
        ),
      );
    }
    return samples;
  }
}
