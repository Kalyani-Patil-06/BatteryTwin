enum NetworkKind {
  wifi,
  cellular4g,
  cellular5g,
  offline;

  String get label => switch (this) {
        NetworkKind.wifi => 'Wi-Fi',
        NetworkKind.cellular4g => '4G LTE',
        NetworkKind.cellular5g => '5G',
        NetworkKind.offline => 'Offline',
      };

  static NetworkKind fromString(String? value) {
    return NetworkKind.values.firstWhere(
      (e) => e.name == value,
      orElse: () => NetworkKind.wifi,
    );
  }
}

enum PowerMeasurementSource {
  hardwareCurrent,
  levelDelta,
  simulatedTrace;

  String get label => switch (this) {
        PowerMeasurementSource.hardwareCurrent => 'Fuel Gauge (mA×mV)',
        PowerMeasurementSource.levelDelta => 'SOC Delta Fallback',
        PowerMeasurementSource.simulatedTrace => 'Recorded Trace Replay',
      };

  static PowerMeasurementSource fromString(String? value) {
    return PowerMeasurementSource.values.firstWhere(
      (e) => e.name == value,
      orElse: () => PowerMeasurementSource.levelDelta,
    );
  }
}

class TelemetrySample {
  const TelemetrySample({
    required this.timestamp,
    required this.batteryLevel,
    required this.voltageMv,
    required this.temperatureC,
    required this.isCharging,
    required this.isPowerSaveMode,
    required this.screenBrightness,
    required this.isScreenOn,
    required this.networkType,
    required this.isGpsActive,
    required this.isCameraActive,
    required this.cpuLoadEstimate,
    required this.filteredPowerMw,
    required this.powerSource,
    this.currentMa,
    this.averageCurrentMa,
    this.chargeCounterUah,
    this.energyCounterNwh,
    this.samplerOverheadPctPerHr = 0.4,
  });

  final DateTime timestamp;
  final int batteryLevel;
  final int voltageMv;
  final double? currentMa;
  final double? averageCurrentMa;
  final int? chargeCounterUah;
  final int? energyCounterNwh;
  final double temperatureC;
  final bool isCharging;
  final bool isPowerSaveMode;
  final double screenBrightness;
  final bool isScreenOn;
  final NetworkKind networkType;
  final bool isGpsActive;
  final bool isCameraActive;
  final double cpuLoadEstimate;
  final double filteredPowerMw;
  final PowerMeasurementSource powerSource;
  final double samplerOverheadPctPerHr;

  double get instantaneousPowerMw {
    if (currentMa != null && voltageMv > 0) {
      return (currentMa!.abs() * voltageMv) / 1000.0;
    }
    return filteredPowerMw;
  }

  double get powerWatts => filteredPowerMw / 1000.0;

  TelemetrySample copyWith({
    DateTime? timestamp,
    int? batteryLevel,
    int? voltageMv,
    double? currentMa,
    double? averageCurrentMa,
    int? chargeCounterUah,
    int? energyCounterNwh,
    double? temperatureC,
    bool? isCharging,
    bool? isPowerSaveMode,
    double? screenBrightness,
    bool? isScreenOn,
    NetworkKind? networkType,
    bool? isGpsActive,
    bool? isCameraActive,
    double? cpuLoadEstimate,
    double? filteredPowerMw,
    PowerMeasurementSource? powerSource,
    double? samplerOverheadPctPerHr,
  }) {
    return TelemetrySample(
      timestamp: timestamp ?? this.timestamp,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      voltageMv: voltageMv ?? this.voltageMv,
      currentMa: currentMa ?? this.currentMa,
      averageCurrentMa: averageCurrentMa ?? this.averageCurrentMa,
      chargeCounterUah: chargeCounterUah ?? this.chargeCounterUah,
      energyCounterNwh: energyCounterNwh ?? this.energyCounterNwh,
      temperatureC: temperatureC ?? this.temperatureC,
      isCharging: isCharging ?? this.isCharging,
      isPowerSaveMode: isPowerSaveMode ?? this.isPowerSaveMode,
      screenBrightness: screenBrightness ?? this.screenBrightness,
      isScreenOn: isScreenOn ?? this.isScreenOn,
      networkType: networkType ?? this.networkType,
      isGpsActive: isGpsActive ?? this.isGpsActive,
      isCameraActive: isCameraActive ?? this.isCameraActive,
      cpuLoadEstimate: cpuLoadEstimate ?? this.cpuLoadEstimate,
      filteredPowerMw: filteredPowerMw ?? this.filteredPowerMw,
      powerSource: powerSource ?? this.powerSource,
      samplerOverheadPctPerHr:
          samplerOverheadPctPerHr ?? this.samplerOverheadPctPerHr,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'timestamp_ms': timestamp.millisecondsSinceEpoch,
      'battery_level': batteryLevel,
      'voltage_mv': voltageMv,
      'current_ma': currentMa,
      'avg_current_ma': averageCurrentMa,
      'charge_counter_uah': chargeCounterUah,
      'energy_counter_nwh': energyCounterNwh,
      'temperature_c': temperatureC,
      'is_charging': isCharging ? 1 : 0,
      'is_power_save': isPowerSaveMode ? 1 : 0,
      'screen_brightness': screenBrightness,
      'is_screen_on': isScreenOn ? 1 : 0,
      'network_type': networkType.name,
      'is_gps_active': isGpsActive ? 1 : 0,
      'is_camera_active': isCameraActive ? 1 : 0,
      'cpu_load': cpuLoadEstimate,
      'filtered_power_mw': filteredPowerMw,
      'power_source': powerSource.name,
      'sampler_overhead': samplerOverheadPctPerHr,
    };
  }

  factory TelemetrySample.fromMap(Map<String, Object?> map) {
    return TelemetrySample(
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp_ms'] as num?)?.toInt() ?? 0,
      ),
      batteryLevel: (map['battery_level'] as num?)?.toInt() ?? 50,
      voltageMv: (map['voltage_mv'] as num?)?.toInt() ?? 3850,
      currentMa: (map['current_ma'] as num?)?.toDouble(),
      averageCurrentMa: (map['avg_current_ma'] as num?)?.toDouble(),
      chargeCounterUah: (map['charge_counter_uah'] as num?)?.toInt(),
      energyCounterNwh: (map['energy_counter_nwh'] as num?)?.toInt(),
      temperatureC: (map['temperature_c'] as num?)?.toDouble() ?? 31.0,
      isCharging: ((map['is_charging'] as num?)?.toInt() ?? 0) == 1,
      isPowerSaveMode: ((map['is_power_save'] as num?)?.toInt() ?? 0) == 1,
      screenBrightness: (map['screen_brightness'] as num?)?.toDouble() ?? 0.5,
      isScreenOn: ((map['is_screen_on'] as num?)?.toInt() ?? 1) == 1,
      networkType: NetworkKind.fromString(map['network_type'] as String?),
      isGpsActive: ((map['is_gps_active'] as num?)?.toInt() ?? 0) == 1,
      isCameraActive: ((map['is_camera_active'] as num?)?.toInt() ?? 0) == 1,
      cpuLoadEstimate: (map['cpu_load'] as num?)?.toDouble() ?? 0.25,
      filteredPowerMw: (map['filtered_power_mw'] as num?)?.toDouble() ?? 1200.0,
      powerSource: PowerMeasurementSource.fromString(
        map['power_source'] as String?,
      ),
      samplerOverheadPctPerHr:
          (map['sampler_overhead'] as num?)?.toDouble() ?? 0.4,
    );
  }
}
