import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';
import '../twin/signal_filter.dart';

class PlatformTelemetryBridge {
  PlatformTelemetryBridge();

  static const _channel = MethodChannel('com.batterytwin/telemetry');
  final Battery _battery = Battery();
  final Connectivity _connectivity = Connectivity();
  final PowerSignalFilter _signalFilter = PowerSignalFilter();

  Future<TelemetrySample> readLiveSample({
    required PowerFingerprint fingerprint,
    required bool isGpsActive,
    required bool isCameraActive,
    required double cpuLoadEstimate,
  }) async {
    final now = DateTime.now();

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final raw = await _channel
            .invokeMapMethod<String, dynamic>('getTelemetrySnapshot');
        if (raw != null) {
          final level = (raw['batteryLevel'] as num?)?.toInt() ?? 50;
          final voltageMv = (raw['voltageMv'] as num?)?.toInt() ?? 3850;
          final currentMa = (raw['currentMa'] as num?)?.toDouble();
          final avgCurrentMa = (raw['avgCurrentMa'] as num?)?.toDouble();
          final chargeCounterUah = (raw['chargeCounterUah'] as num?)?.toInt();
          final energyCounterNwh = (raw['energyCounterNwh'] as num?)?.toInt();
          final tempC = (raw['temperatureC'] as num?)?.toDouble() ?? 31.0;
          final isCharging = (raw['isCharging'] as bool?) ?? false;
          final isPowerSave = (raw['isPowerSaveMode'] as bool?) ?? false;
          final brightness =
              (raw['screenBrightness'] as num?)?.toDouble() ?? 0.6;
          final isScreenOn = (raw['isScreenOn'] as bool?) ?? true;
          final net = NetworkKind.fromString(raw['networkType'] as String?);
          final hasHw = (raw['hasHardwareCurrent'] as bool?) ?? false;

          double filteredMw;
          PowerMeasurementSource source;

          if (hasHw && currentMa != null && !isCharging) {
            final rawMw = (currentMa.abs() * voltageMv) / 1000.0;
            filteredMw = _signalFilter.updateFromHardware(
              rawPowerMw: rawMw,
              isCharging: isCharging,
            );
            source = PowerMeasurementSource.hardwareCurrent;
          } else {
            filteredMw = _signalFilter.updateFromSocDelta(
              batteryLevel: level,
              timestamp: now,
              totalEnergyWh: fingerprint.totalEnergyWh,
              priorEstimateMw: _signalFilter.currentEstimateMw,
            );
            source = PowerMeasurementSource.levelDelta;
          }

          return TelemetrySample(
            timestamp: now,
            batteryLevel: level,
            voltageMv: voltageMv,
            currentMa: currentMa,
            averageCurrentMa: avgCurrentMa,
            chargeCounterUah: chargeCounterUah,
            energyCounterNwh: energyCounterNwh,
            temperatureC: tempC,
            isCharging: isCharging,
            isPowerSaveMode: isPowerSave,
            screenBrightness: brightness,
            isScreenOn: isScreenOn,
            networkType: net,
            isGpsActive: isGpsActive,
            isCameraActive: isCameraActive,
            cpuLoadEstimate: cpuLoadEstimate,
            filteredPowerMw: filteredMw,
            powerSource: source,
          );
        }
      } on PlatformException {
        // Fall through to cross-platform plugins
      } on MissingPluginException {
        // Fall through to cross-platform plugins
      }
    }

    // Fallback path (non-Android or unit-test environment)
    final level = await _safeBatteryLevel();
    final state = await _safeBatteryState();
    final net = await _safeConnectivity();
    final filteredMw = _signalFilter.updateFromSocDelta(
      batteryLevel: level,
      timestamp: now,
      totalEnergyWh: fingerprint.totalEnergyWh,
      priorEstimateMw: 1250.0,
    );

    return TelemetrySample(
      timestamp: now,
      batteryLevel: level,
      voltageMv: 3850,
      temperatureC: 31.5,
      isCharging: state == BatteryState.charging || state == BatteryState.full,
      isPowerSaveMode: false,
      screenBrightness: 0.65,
      isScreenOn: true,
      networkType: net,
      isGpsActive: isGpsActive,
      isCameraActive: isCameraActive,
      cpuLoadEstimate: cpuLoadEstimate,
      filteredPowerMw: filteredMw,
      powerSource: PowerMeasurementSource.levelDelta,
    );
  }

  Future<bool> hasUsagePermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasUsagePermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getUsageStats() async {
    try {
      final list = await _channel.invokeListMethod<dynamic>('getUsageStats');
      if (list == null) return [];
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> openUsageSettings() async {
    try {
      await _channel.invokeMethod('openUsageSettings');
    } catch (_) {}
  }

  Future<void> openBatterySaverSettings() async {
    try {
      await _channel.invokeMethod('openBatterySaverSettings');
    } catch (_) {}
  }

  Future<void> openNetworkSettings() async {
    try {
      await _channel.invokeMethod('openNetworkSettings');
    } catch (_) {}
  }

  Future<void> setForegroundSampler(bool enable) async {
    try {
      await _channel.invokeMethod(
        enable ? 'startForegroundSampler' : 'stopForegroundSampler',
      );
    } catch (_) {}
  }

  Future<String> getAppPrivateDir() async {
    try {
      final path = await _channel.invokeMethod<String>('getAppPrivateDir');
      if (path != null && path.isNotEmpty) return path;
    } catch (_) {}
    return '';
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {}
  }

  Future<bool> isAirplaneModeOn() async {
    try {
      return await _channel.invokeMethod<bool>('isAirplaneModeOn') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showGuardNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _channel.invokeMethod('showGuardNotification', {
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  Future<void> requestNotificationPermission() async {
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  Future<void> setAppBrightness(double brightness) async {
    try {
      await ScreenBrightness.instance
          .setApplicationScreenBrightness(brightness.clamp(0.15, 1.0));
    } catch (_) {}
  }

  Future<void> resetAppBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } catch (_) {}
  }

  Future<int> _safeBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return 38;
    }
  }

  Future<BatteryState> _safeBatteryState() async {
    try {
      return await _battery.batteryState;
    } catch (_) {
      return BatteryState.discharging;
    }
  }

  Future<NetworkKind> _safeConnectivity() async {
    try {
      final res = await _connectivity.checkConnectivity();
      if (res.contains(ConnectivityResult.wifi)) return NetworkKind.wifi;
      if (res.contains(ConnectivityResult.mobile)) return NetworkKind.cellular4g;
      return NetworkKind.offline;
    } catch (_) {
      return NetworkKind.wifi;
    }
  }
}
