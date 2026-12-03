import 'package:batterytwin/core/data/greenhub_priors.dart';
import 'package:batterytwin/core/models/mission_contract.dart';
import 'package:batterytwin/core/models/telemetry_sample.dart';
import 'package:batterytwin/core/twin/power_model.dart';
import 'package:batterytwin/core/twin/signal_filter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PowerModel predicts higher draw with Nav + 5G + bright screen interaction', () {
    final fp = GreenHubPriors.defaultPrior();
    final wifiState = ActiveWorkloadState(
      screenOn: true,
      brightness: 0.5,
      cpuLoad: 0.45,
      gpsActive: true,
      gpsHighAccuracy: true,
      cameraActive: false,
      cameraPreviewPaused: false,
      videoRecording: false,
      videoResolution: VideoResolutionPreset.p1080,
      networkType: NetworkKind.wifi,
      audioActive: false,
      hotspotActive: false,
      temperatureC: 31.0,
    );
    final nav5gBright = wifiState.copyWith(
      brightness: 0.85,
      networkType: NetworkKind.cellular5g,
    );

    final wifiMw = PowerModel.predictPowerMw(fp, wifiState);
    final fiveGMw = PowerModel.predictPowerMw(fp, nav5gBright);

    expect(fiveGMw, greaterThan(wifiMw + fp.interactionNav5gBrightMw));
  });

  test('Online calibration adapts device coefficients toward observed draw', () {
    var fp = GreenHubPriors.defaultPrior();
    final sample = TelemetrySample(
      timestamp: DateTime.now(),
      batteryLevel: 42,
      voltageMv: 3820,
      currentMa: 920,
      temperatureC: 35.5,
      isCharging: false,
      isPowerSaveMode: false,
      screenBrightness: 0.9,
      isScreenOn: true,
      networkType: NetworkKind.cellular5g,
      isGpsActive: true,
      isCameraActive: false,
      cpuLoadEstimate: 0.5,
      filteredPowerMw: 3514.0,
      powerSource: PowerMeasurementSource.hardwareCurrent,
    );

    final initialPred = PowerModel.predictSampleMw(fp, sample);
    for (var i = 0; i < 8; i++) {
      fp = PowerModel.calibrateStep(current: fp, sample: sample);
    }
    final calibratedPred = PowerModel.predictSampleMw(fp, sample);

    expect(fp.calibrationSamples, 8);
    expect((calibratedPred - 3514.0).abs(), lessThan((initialPred - 3514.0).abs()));
  });

  test('Kalman signal filter smooths spikes and handles SOC-delta fallback', () {
    final filter = PowerSignalFilter();
    final s1 = filter.updateFromHardware(rawPowerMw: 2000, isCharging: false);
    filter.updateFromHardware(rawPowerMw: 2040, isCharging: false);
    final s3 = filter.updateFromHardware(rawPowerMw: 4500, isCharging: false);
    final s4 = filter.updateFromHardware(rawPowerMw: 1990, isCharging: false);
    expect(s1, 2000);
    expect(s3, lessThan(2200));
    expect(s4, lessThan(2150));

    final now = DateTime.now();
    filter.updateFromSocDelta(
      batteryLevel: 50,
      timestamp: now,
      totalEnergyWh: 17.3,
      priorEstimateMw: 1200,
    );
    final inferred = filter.updateFromSocDelta(
      batteryLevel: 48,
      timestamp: now.add(const Duration(minutes: 6)),
      totalEnergyWh: 17.3,
      priorEstimateMw: 1200,
    );
    expect(inferred, greaterThan(1200));
  });
}
