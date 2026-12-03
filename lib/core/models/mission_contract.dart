enum ActivityType {
  navigation,
  cameraStills,
  videoRecording,
  videoCall,
  musicStreaming,
  hotspot,
  idleStandby;

  String get label => switch (this) {
        ActivityType.navigation => 'GPS Navigation',
        ActivityType.cameraStills => 'Camera Stills',
        ActivityType.videoRecording => 'Video Recording',
        ActivityType.videoCall => 'Video Call',
        ActivityType.musicStreaming => 'Music Streaming',
        ActivityType.hotspot => 'Mobile Hotspot',
        ActivityType.idleStandby => 'Standby / Transit',
      };

  bool get usesGps =>
      this == ActivityType.navigation || this == ActivityType.cameraStills;

  bool get usesCamera =>
      this == ActivityType.cameraStills ||
      this == ActivityType.videoRecording ||
      this == ActivityType.videoCall;

  bool get screenUsuallyOn =>
      this != ActivityType.musicStreaming &&
      this != ActivityType.hotspot &&
      this != ActivityType.idleStandby;
}

enum VideoResolutionPreset {
  p720,
  p1080,
  p4k;

  String get label => switch (this) {
        VideoResolutionPreset.p720 => '720p',
        VideoResolutionPreset.p1080 => '1080p',
        VideoResolutionPreset.p4k => '4K',
      };
}

class MissionSegment {
  const MissionSegment({
    required this.activity,
    required this.durationMinutes,
    this.targetBrightness = 0.75,
    this.videoResolution = VideoResolutionPreset.p1080,
    this.gpsHighAccuracy = true,
  });

  final ActivityType activity;
  final int durationMinutes;
  final double targetBrightness;
  final VideoResolutionPreset videoResolution;
  final bool gpsHighAccuracy;

  MissionSegment copyWith({
    ActivityType? activity,
    int? durationMinutes,
    double? targetBrightness,
    VideoResolutionPreset? videoResolution,
    bool? gpsHighAccuracy,
  }) {
    return MissionSegment(
      activity: activity ?? this.activity,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      targetBrightness: targetBrightness ?? this.targetBrightness,
      videoResolution: videoResolution ?? this.videoResolution,
      gpsHighAccuracy: gpsHighAccuracy ?? this.gpsHighAccuracy,
    );
  }
}

class ComfortConstraint {
  const ComfortConstraint({
    this.minVideoResolution = VideoResolutionPreset.p720,
    this.minBrightness = 0.30,
    this.allowGpsRelaxation = true,
    this.allowPreviewPause = true,
    this.allowSyncDeferral = true,
    this.allowAutoDimWhenStationary = true,
    this.allowNetworkDowngrade = false,
  });

  final VideoResolutionPreset minVideoResolution;
  final double minBrightness;
  final bool allowGpsRelaxation;
  final bool allowPreviewPause;
  final bool allowSyncDeferral;
  final bool allowAutoDimWhenStationary;
  final bool allowNetworkDowngrade;

  ComfortConstraint copyWith({
    VideoResolutionPreset? minVideoResolution,
    double? minBrightness,
    bool? allowGpsRelaxation,
    bool? allowPreviewPause,
    bool? allowSyncDeferral,
    bool? allowAutoDimWhenStationary,
    bool? allowNetworkDowngrade,
  }) {
    return ComfortConstraint(
      minVideoResolution: minVideoResolution ?? this.minVideoResolution,
      minBrightness: minBrightness ?? this.minBrightness,
      allowGpsRelaxation: allowGpsRelaxation ?? this.allowGpsRelaxation,
      allowPreviewPause: allowPreviewPause ?? this.allowPreviewPause,
      allowSyncDeferral: allowSyncDeferral ?? this.allowSyncDeferral,
      allowAutoDimWhenStationary:
          allowAutoDimWhenStationary ?? this.allowAutoDimWhenStationary,
      allowNetworkDowngrade:
          allowNetworkDowngrade ?? this.allowNetworkDowngrade,
    );
  }
}

class MissionContract {
  const MissionContract({
    required this.id,
    required this.title,
    required this.segments,
    required this.chargerAvailableAtMinute,
    required this.requiredEndSocPercent,
    this.targetSuccessProbability = 0.90,
    this.constraints = const ComfortConstraint(),
  });

  final String id;
  final String title;
  final List<MissionSegment> segments;
  final int chargerAvailableAtMinute;
  final double requiredEndSocPercent;
  final double targetSuccessProbability;
  final ComfortConstraint constraints;

  int get activeMinutes =>
      segments.fold<int>(0, (sum, seg) => sum + seg.durationMinutes);

  int get totalHorizonMinutes =>
      chargerAvailableAtMinute > activeMinutes
          ? chargerAvailableAtMinute
          : activeMinutes;

  MissionContract copyWith({
    String? id,
    String? title,
    List<MissionSegment>? segments,
    int? chargerAvailableAtMinute,
    double? requiredEndSocPercent,
    double? targetSuccessProbability,
    ComfortConstraint? constraints,
  }) {
    return MissionContract(
      id: id ?? this.id,
      title: title ?? this.title,
      segments: segments ?? this.segments,
      chargerAvailableAtMinute:
          chargerAvailableAtMinute ?? this.chargerAvailableAtMinute,
      requiredEndSocPercent:
          requiredEndSocPercent ?? this.requiredEndSocPercent,
      targetSuccessProbability:
          targetSuccessProbability ?? this.targetSuccessProbability,
      constraints: constraints ?? this.constraints,
    );
  }

  /// Headline prompt scenario: Navigation + Camera + Video for 90 min, charger in 2 hours.
  factory MissionContract.hackathonDemo() {
    return const MissionContract(
      id: 'demo_nav_cam_video',
      title: 'Field Capture: Nav + Camera + Video (90m)',
      chargerAvailableAtMinute: 120,
      requiredEndSocPercent: 5.0,
      targetSuccessProbability: 0.90,
      segments: [
        MissionSegment(
          activity: ActivityType.navigation,
          durationMinutes: 45,
          targetBrightness: 0.85,
          gpsHighAccuracy: true,
        ),
        MissionSegment(
          activity: ActivityType.cameraStills,
          durationMinutes: 20,
          targetBrightness: 0.80,
          gpsHighAccuracy: true,
        ),
        MissionSegment(
          activity: ActivityType.videoRecording,
          durationMinutes: 25,
          targetBrightness: 0.75,
          videoResolution: VideoResolutionPreset.p1080,
        ),
      ],
    );
  }

  /// Ideation 2 travel scenario: Nav + Video Call + Music + Camera over 120 min.
  factory MissionContract.travelMix() {
    return const MissionContract(
      id: 'travel_mix_120',
      title: 'Travel Mix: Nav + Call + Music + Cam',
      chargerAvailableAtMinute: 120,
      requiredEndSocPercent: 8.0,
      targetSuccessProbability: 0.90,
      segments: [
        MissionSegment(
          activity: ActivityType.navigation,
          durationMinutes: 60,
          targetBrightness: 0.80,
          gpsHighAccuracy: true,
        ),
        MissionSegment(
          activity: ActivityType.videoCall,
          durationMinutes: 20,
          targetBrightness: 0.75,
          videoResolution: VideoResolutionPreset.p1080,
        ),
        MissionSegment(
          activity: ActivityType.musicStreaming,
          durationMinutes: 30,
          targetBrightness: 0.30,
        ),
        MissionSegment(
          activity: ActivityType.cameraStills,
          durationMinutes: 10,
          targetBrightness: 0.80,
        ),
      ],
    );
  }
}
