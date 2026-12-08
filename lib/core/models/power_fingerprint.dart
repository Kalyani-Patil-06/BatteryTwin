class PowerFingerprint {
  const PowerFingerprint({
    required this.baselineIdleMw,
    required this.screenBaseMw,
    required this.screenMaxBrightnessMw,
    required this.cpuActiveMw,
    required this.gpsHighFreqMw,
    required this.gpsRelaxedMw,
    required this.cameraPreviewMw,
    required this.video720pMw,
    required this.video1080pMw,
    required this.video4kMw,
    required this.networkWifiMw,
    required this.network4gMw,
    required this.network5gMw,
    required this.audioPlaybackMw,
    required this.hotspotMw,
    required this.interactionNav5gBrightMw,
    required this.thermalSlopePerDegC,
    required this.batteryCapacityMah,
    required this.nominalVoltageMv,
    required this.shutdownCutoffSoc,
    required this.calibrationSamples,
    required this.preCalibrationMaePct,
    required this.postCalibrationMaePct,
    required this.sourceLabel,
    required this.lastCalibratedAt,
  });

  final double baselineIdleMw;
  final double screenBaseMw;
  final double screenMaxBrightnessMw;
  final double cpuActiveMw;
  final double gpsHighFreqMw;
  final double gpsRelaxedMw;
  final double cameraPreviewMw;
  final double video720pMw;
  final double video1080pMw;
  final double video4kMw;
  final double networkWifiMw;
  final double network4gMw;
  final double network5gMw;
  final double audioPlaybackMw;
  final double hotspotMw;
  /// Learned non-linear interaction penalty when high brightness + GPS + 5G run concurrently.
  final double interactionNav5gBrightMw;
  /// Additional power draw / efficiency penalty per °C above 35°C.
  final double thermalSlopePerDegC;
  final double batteryCapacityMah;
  final double nominalVoltageMv;
  /// Non-zero terminal voltage cutoff SOC (phones shut down above 0% under heavy load/heat).
  final double shutdownCutoffSoc;
  final int calibrationSamples;
  final double preCalibrationMaePct;
  final double postCalibrationMaePct;
  final String sourceLabel;
  final DateTime lastCalibratedAt;

  /// Total usable watt-hours of the battery pack.
  double get totalEnergyWh => (batteryCapacityMah * nominalVoltageMv) / 1e6;

  /// Watts at full brightness (used in the Battery Fingerprint screen).
  double get fullScreenWatts => (screenBaseMw + screenMaxBrightnessMw) / 1000.0;

  PowerFingerprint copyWith({
    double? baselineIdleMw,
    double? screenBaseMw,
    double? screenMaxBrightnessMw,
    double? cpuActiveMw,
    double? gpsHighFreqMw,
    double? gpsRelaxedMw,
    double? cameraPreviewMw,
    double? video720pMw,
    double? video1080pMw,
    double? video4kMw,
    double? networkWifiMw,
    double? network4gMw,
    double? network5gMw,
    double? audioPlaybackMw,
    double? hotspotMw,
    double? interactionNav5gBrightMw,
    double? thermalSlopePerDegC,
    double? batteryCapacityMah,
    double? nominalVoltageMv,
    double? shutdownCutoffSoc,
    int? calibrationSamples,
    double? preCalibrationMaePct,
    double? postCalibrationMaePct,
    String? sourceLabel,
    DateTime? lastCalibratedAt,
  }) {
    return PowerFingerprint(
      baselineIdleMw: baselineIdleMw ?? this.baselineIdleMw,
      screenBaseMw: screenBaseMw ?? this.screenBaseMw,
      screenMaxBrightnessMw:
          screenMaxBrightnessMw ?? this.screenMaxBrightnessMw,
      cpuActiveMw: cpuActiveMw ?? this.cpuActiveMw,
      gpsHighFreqMw: gpsHighFreqMw ?? this.gpsHighFreqMw,
      gpsRelaxedMw: gpsRelaxedMw ?? this.gpsRelaxedMw,
      cameraPreviewMw: cameraPreviewMw ?? this.cameraPreviewMw,
      video720pMw: video720pMw ?? this.video720pMw,
      video1080pMw: video1080pMw ?? this.video1080pMw,
      video4kMw: video4kMw ?? this.video4kMw,
      networkWifiMw: networkWifiMw ?? this.networkWifiMw,
      network4gMw: network4gMw ?? this.network4gMw,
      network5gMw: network5gMw ?? this.network5gMw,
      audioPlaybackMw: audioPlaybackMw ?? this.audioPlaybackMw,
      hotspotMw: hotspotMw ?? this.hotspotMw,
      interactionNav5gBrightMw:
          interactionNav5gBrightMw ?? this.interactionNav5gBrightMw,
      thermalSlopePerDegC: thermalSlopePerDegC ?? this.thermalSlopePerDegC,
      batteryCapacityMah: batteryCapacityMah ?? this.batteryCapacityMah,
      nominalVoltageMv: nominalVoltageMv ?? this.nominalVoltageMv,
      shutdownCutoffSoc: shutdownCutoffSoc ?? this.shutdownCutoffSoc,
      calibrationSamples: calibrationSamples ?? this.calibrationSamples,
      preCalibrationMaePct: preCalibrationMaePct ?? this.preCalibrationMaePct,
      postCalibrationMaePct:
          postCalibrationMaePct ?? this.postCalibrationMaePct,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      lastCalibratedAt: lastCalibratedAt ?? this.lastCalibratedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'baseline_idle_mw': baselineIdleMw,
      'screen_base_mw': screenBaseMw,
      'screen_max_mw': screenMaxBrightnessMw,
      'cpu_active_mw': cpuActiveMw,
      'gps_high_mw': gpsHighFreqMw,
      'gps_relaxed_mw': gpsRelaxedMw,
      'camera_preview_mw': cameraPreviewMw,
      'video_720p_mw': video720pMw,
      'video_1080p_mw': video1080pMw,
      'video_4k_mw': video4kMw,
      'net_wifi_mw': networkWifiMw,
      'net_4g_mw': network4gMw,
      'net_5g_mw': network5gMw,
      'audio_mw': audioPlaybackMw,
      'hotspot_mw': hotspotMw,
      'interaction_mw': interactionNav5gBrightMw,
      'thermal_slope': thermalSlopePerDegC,
      'capacity_mah': batteryCapacityMah,
      'nominal_mv': nominalVoltageMv,
      'shutdown_cutoff_soc': shutdownCutoffSoc,
      'calibration_samples': calibrationSamples,
      'pre_mae': preCalibrationMaePct,
      'post_mae': postCalibrationMaePct,
      'source_label': sourceLabel,
      'last_calibrated_ms': lastCalibratedAt.millisecondsSinceEpoch,
    };
  }

  factory PowerFingerprint.fromMap(Map<String, Object?> map) {
    return PowerFingerprint(
      baselineIdleMw: (map['baseline_idle_mw'] as num?)?.toDouble() ?? 140,
      screenBaseMw: (map['screen_base_mw'] as num?)?.toDouble() ?? 280,
      screenMaxBrightnessMw: (map['screen_max_mw'] as num?)?.toDouble() ?? 920,
      cpuActiveMw: (map['cpu_active_mw'] as num?)?.toDouble() ?? 850,
      gpsHighFreqMw: (map['gps_high_mw'] as num?)?.toDouble() ?? 430,
      gpsRelaxedMw: (map['gps_relaxed_mw'] as num?)?.toDouble() ?? 170,
      cameraPreviewMw: (map['camera_preview_mw'] as num?)?.toDouble() ?? 1150,
      video720pMw: (map['video_720p_mw'] as num?)?.toDouble() ?? 1550,
      video1080pMw: (map['video_1080p_mw'] as num?)?.toDouble() ?? 2150,
      video4kMw: (map['video_4k_mw'] as num?)?.toDouble() ?? 3100,
      networkWifiMw: (map['net_wifi_mw'] as num?)?.toDouble() ?? 180,
      network4gMw: (map['net_4g_mw'] as num?)?.toDouble() ?? 520,
      network5gMw: (map['net_5g_mw'] as num?)?.toDouble() ?? 920,
      audioPlaybackMw: (map['audio_mw'] as num?)?.toDouble() ?? 220,
      hotspotMw: (map['hotspot_mw'] as num?)?.toDouble() ?? 1100,
      interactionNav5gBrightMw:
          (map['interaction_mw'] as num?)?.toDouble() ?? 240,
      thermalSlopePerDegC: (map['thermal_slope'] as num?)?.toDouble() ?? 35,
      batteryCapacityMah: (map['capacity_mah'] as num?)?.toDouble() ?? 4500,
      nominalVoltageMv: (map['nominal_mv'] as num?)?.toDouble() ?? 3850,
      shutdownCutoffSoc: (map['shutdown_cutoff_soc'] as num?)?.toDouble() ?? 4.0,
      calibrationSamples: (map['calibration_samples'] as num?)?.toInt() ?? 0,
      preCalibrationMaePct: (map['pre_mae'] as num?)?.toDouble() ?? 4.8,
      postCalibrationMaePct: (map['post_mae'] as num?)?.toDouble() ?? 1.9,
      sourceLabel:
          (map['source_label'] as String?) ?? 'Initial priors, calibrated on-device',
      lastCalibratedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['last_calibrated_ms'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}
