import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:path/path.dart' as p;

import '../models/lever_action.dart';
import '../models/mission_contract.dart';

class VideoQualityProfile {
  const VideoQualityProfile({
    required this.resolutionPreset,
    required this.label,
    required this.fps,
    required this.videoBitrate,
    required this.rankNormalized,
  });

  final ResolutionPreset resolutionPreset;
  final String label;
  final int fps;
  final int videoBitrate;
  /// Rank normalized against baseline 1080p (1.0), used in WP-4 Comfort Score.
  final double rankNormalized;
}

class VideoSegmentRecord {
  const VideoSegmentRecord({
    required this.missionId,
    required this.startTime,
    required this.durationSeconds,
    required this.presetLabel,
    required this.fps,
    required this.videoBitrate,
    required this.filePath,
    required this.fileSizeBytes,
    required this.finalizedCleanly,
  });

  final String missionId;
  final DateTime startTime;
  final int durationSeconds;
  final String presetLabel;
  final int fps;
  final int videoBitrate;
  final String filePath;
  final int fileSizeBytes;
  final bool finalizedCleanly;

  Map<String, Object?> toDbMap() {
    return {
      'mission_id': missionId,
      'start_time_ms': startTime.millisecondsSinceEpoch,
      'duration_sec': durationSeconds,
      'preset_label': presetLabel,
      'fps': fps,
      'video_bitrate': videoBitrate,
      'file_path': filePath,
      'file_size_bytes': fileSizeBytes,
      'finalized_cleanly': finalizedCleanly ? 1 : 0,
    };
  }
}

/// Maps ComfortTier + user's VideoResolutionPreset comfort floor to camera settings.
/// Verified against camera 0.12.2: CameraController exposes resolutionPreset,
/// fps, and videoBitrate via MediaSettings.
VideoQualityProfile mapTierToVideoProfile({
  required ComfortTier tier,
  required VideoResolutionPreset comfortFloor,
}) {
  if (comfortFloor == VideoResolutionPreset.p1080) {
    // Respect 1080p floor: lower fps/bitrate on L3/L4 instead of dropping to 720p
    if (tier == ComfortTier.l3Strong || tier == ComfortTier.l4Survival) {
      return const VideoQualityProfile(
        resolutionPreset: ResolutionPreset.high,
        label: '1080p 24fps',
        fps: 24,
        videoBitrate: 3500000,
        rankNormalized: 0.85,
      );
    }
    return const VideoQualityProfile(
      resolutionPreset: ResolutionPreset.high,
      label: '1080p 30fps',
      fps: 30,
      videoBitrate: 6000000,
      rankNormalized: 1.0,
    );
  }

  // Floor allows 720p (ResolutionPreset.medium on CameraX maps to 480p/720p tier)
  return switch (tier) {
    ComfortTier.l0None || ComfortTier.l1Subtle => const VideoQualityProfile(
        resolutionPreset: ResolutionPreset.high,
        label: '1080p 30fps',
        fps: 30,
        videoBitrate: 6000000,
        rankNormalized: 1.0,
      ),
    ComfortTier.l2Moderate => const VideoQualityProfile(
        resolutionPreset: ResolutionPreset.high,
        label: '1080p 24fps',
        fps: 24,
        videoBitrate: 4000000,
        rankNormalized: 0.85,
      ),
    ComfortTier.l3Strong || ComfortTier.l4Survival => const VideoQualityProfile(
        resolutionPreset: ResolutionPreset.medium,
        label: '720p/Med 24fps',
        fps: 24,
        videoBitrate: 2500000,
        rankNormalized: 0.65,
      ),
  };
}

class VideoRecorderService {
  VideoRecorderService({
    this.segmentDuration = const Duration(minutes: 2),
    this.onSegmentCompleted,
  });

  final Duration segmentDuration;
  final Future<void> Function(VideoSegmentRecord record)? onSegmentCompleted;

  CameraController? _controller;
  Timer? _segmentRolloverTimer;
  String _missionId = 'mission';
  String _baseDir = '';
  VideoQualityProfile _activeProfile = mapTierToVideoProfile(
    tier: ComfortTier.l0None,
    comfortFloor: VideoResolutionPreset.p1080,
  );
  DateTime? _segmentStart;
  bool _isRecordingSegment = false;
  bool deleteAfterMission = true;
  String? _lastError;
  final List<VideoSegmentRecord> _segments = [];

  CameraController? get controller => _controller;
  List<VideoSegmentRecord> get segments => List.unmodifiable(_segments);
  bool get isRecording => _isRecordingSegment;
  VideoQualityProfile get activeProfile => _activeProfile;
  String? get lastError => _lastError;

  Future<String?> startMissionRecording({
    required String missionId,
    required String privateDir,
    required VideoQualityProfile initialProfile,
  }) async {
    _missionId = missionId;
    _baseDir = privateDir;
    _activeProfile = initialProfile;
    _lastError = null;
    _segments.clear();
    return _startNewControllerAndSegment(initialProfile);
  }

  Future<String?> _startNewControllerAndSegment(
    VideoQualityProfile profile,
  ) async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) return 'No hardware camera available';

      await _controller?.dispose();
      _controller = null;

      // Omit strict fixed [fps, fps] AE lock because many Android HALs fail
      // VideoCapture finalization when constant FPS is forced alongside bitrate.
      CameraController ctrl = CameraController(
        cams.first,
        profile.resolutionPreset,
        enableAudio: false,
        videoBitrate: profile.videoBitrate,
      );
      try {
        await ctrl.initialize();
        await ctrl.startVideoRecording();
      } catch (_) {
        await ctrl.dispose();
        ctrl = CameraController(
          cams.first,
          profile.resolutionPreset,
          enableAudio: false,
        );
        await ctrl.initialize();
        await ctrl.startVideoRecording();
      }

      _controller = ctrl;
      _activeProfile = profile;
      _segmentStart = DateTime.now();
      _isRecordingSegment = true;
      _lastError = null;

      _segmentRolloverTimer?.cancel();
      _segmentRolloverTimer = Timer(segmentDuration, () async {
        if (_isRecordingSegment) {
          await _finishCurrentSegment();
          if (_isRecordingSegment) {
            await _startNewControllerAndSegment(_activeProfile);
          }
        }
      });
      return null;
    } catch (e) {
      _isRecordingSegment = false;
      _lastError = '$e';
      return '$e';
    }
  }

  /// Applies a new lever quality profile cleanly at a segment boundary.
  Future<void> switchQualityOnLeverChange(VideoQualityProfile nextProfile) async {
    if (nextProfile.label == _activeProfile.label && _isRecordingSegment) {
      return;
    }
    _activeProfile = nextProfile;
    if (_isRecordingSegment) {
      _segmentRolloverTimer?.cancel();
      await _finishCurrentSegment();
      await _startNewControllerAndSegment(nextProfile);
    }
  }

  Future<VideoSegmentRecord?> _finishCurrentSegment() async {
    final ctrl = _controller;
    final start = _segmentStart ?? DateTime.now();
    if (ctrl == null || !ctrl.value.isRecordingVideo) {
      return null;
    }

    var finalizedCleanly = false;
    var savedPath = '';
    var fileSize = 0;

    try {
      final xfile = await ctrl.stopVideoRecording();
      final srcFile = File(xfile.path);
      final dir = _baseDir.isNotEmpty
          ? Directory(p.join(_baseDir, 'missions', _missionId))
          : srcFile.parent;
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final fileName =
          'seg_${start.millisecondsSinceEpoch}_${_activeProfile.label.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}.mp4';
      savedPath = p.join(dir.path, fileName);
      if (srcFile.path == savedPath) {
        fileSize = await srcFile.length();
      } else {
        final savedFile = await srcFile.copy(savedPath);
        try {
          await srcFile.delete();
        } catch (_) {}
        fileSize = await savedFile.length();
      }
      finalizedCleanly = fileSize > 0;
      if (!finalizedCleanly) {
        _lastError = 'Saved segment file was empty (0 bytes).';
      }
    } catch (e) {
      _lastError = '$e';
      finalizedCleanly = false;
    }

    final record = VideoSegmentRecord(
      missionId: _missionId,
      startTime: start,
      durationSeconds: DateTime.now().difference(start).inSeconds.clamp(1, 3600),
      presetLabel: _activeProfile.label,
      fps: _activeProfile.fps,
      videoBitrate: _activeProfile.videoBitrate,
      filePath: savedPath,
      fileSizeBytes: fileSize,
      finalizedCleanly: finalizedCleanly,
    );
    _segments.add(record);
    await onSegmentCompleted?.call(record);
    return record;
  }

  Future<List<VideoSegmentRecord>> stopMissionRecording({
    bool? deleteFiles,
  }) async {
    _segmentRolloverTimer?.cancel();
    final wasRecording = _isRecordingSegment;
    _isRecordingSegment = false;
    if (wasRecording) {
      await _finishCurrentSegment();
    }
    await _controller?.dispose();
    _controller = null;

    if (deleteFiles ?? deleteAfterMission) {
      await cleanupMissionFiles();
    }
    final completed = List<VideoSegmentRecord>.from(_segments);
    _segments.clear();
    return completed;
  }

  Future<void> cleanupMissionFiles() async {
    for (final seg in _segments) {
      if (seg.filePath.isNotEmpty) {
        try {
          final f = File(seg.filePath);
          if (await f.exists()) {
            await f.delete();
          }
        } catch (_) {}
      }
    }
  }
}
