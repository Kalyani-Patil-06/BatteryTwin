import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/models/mission_contract.dart';
import '../../core/state/twin_controller.dart';
import '../../main.dart';
import '../widgets/section_header.dart';

class MissionRunnerScreen extends ConsumerStatefulWidget {
  const MissionRunnerScreen({super.key});

  @override
  ConsumerState<MissionRunnerScreen> createState() =>
      _MissionRunnerScreenState();
}

class _MissionRunnerScreenState extends ConsumerState<MissionRunnerScreen> {
  CameraController? _cameraController;
  StreamSubscription<Position>? _gpsSub;
  String? _gpsCoords;
  String? _cameraNote;

  @override
  void dispose() {
    _gpsSub?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _toggleGps(bool enable) async {
    final ctrl = ref.read(twinControllerProvider.notifier);
    await _gpsSub?.cancel();
    _gpsSub = null;

    if (!enable) {
      ctrl.setRunnerHardwareState(gpsActive: false);
      setState(() => _gpsCoords = null);
      return;
    }

    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      ctrl.setRunnerHardwareState(gpsActive: true);
      setState(() => _gpsCoords = 'Location permission denied (model active)');
      return;
    }

    final distanceFilter =
        ref.read(twinControllerProvider).gpsDistanceFilterMeters;
    ctrl.setRunnerHardwareState(gpsActive: true);
    setState(() => _gpsCoords = 'Acquiring GPS...');

    try {
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: LocationSettings(
          accuracy: distanceFilter > 0
              ? LocationAccuracy.medium
              : LocationAccuracy.high,
          distanceFilter: distanceFilter,
        ),
      ).listen(
        (pos) {
          if (mounted) {
            setState(() {
              _gpsCoords =
                  '${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)} (±${pos.accuracy.round()}m)';
            });
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _gpsCoords = 'GPS fallback active');
          }
        },
      );
    } catch (_) {
      setState(() => _gpsCoords = 'GPS fallback active');
    }
  }

  Future<void> _toggleCamera(bool enable) async {
    final ctrl = ref.read(twinControllerProvider.notifier);
    if (!enable) {
      await _cameraController?.dispose();
      _cameraController = null;
      ctrl.setRunnerHardwareState(cameraActive: false);
      setState(() => _cameraNote = null);
      return;
    }

    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        ctrl.setRunnerHardwareState(cameraActive: true);
        setState(() => _cameraNote = 'No camera hardware detected');
        return;
      }

      final preset = ref.read(twinControllerProvider).videoPreset ==
              VideoResolutionPreset.p720
          ? ResolutionPreset.medium
          : ResolutionPreset.high;

      final controller = CameraController(
        cams.first,
        preset,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return;
      _cameraController = controller;
      ctrl.setRunnerHardwareState(cameraActive: true);
      setState(() => _cameraNote = null);
    } catch (e) {
      ctrl.setRunnerHardwareState(cameraActive: true);
      setState(() => _cameraNote = 'Camera preview unavailable ($e)');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(twinControllerProvider);
    final ctrl = ref.read(twinControllerProvider.notifier);

    final elapsedFormatted = _formatDuration(state.missionElapsedSeconds);
    final isDrifting = state.driftAssessment.isDrifting;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const ScreenSectionHeader(
          eyebrow: '03 / MISSION CONTROL',
          title: 'Mission Runner',
          subtitle: 'Watch your battery plan adapt in real time.',
        ),
        const SizedBox(height: 16),

        // Dark Forest Hero Timer Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.darkSurface,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.darkSurfaceMuted,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      state.missionRunning
                          ? Icons.bolt_rounded
                          : Icons.hourglass_bottom_rounded,
                      size: 13,
                      color: AppColors.mintText,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      state.missionRunning ? 'Active' : 'Standby',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.mintText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'ELAPSED TIME',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                elapsedFormatted,
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 1.0,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    if (state.missionRunning) {
                      await _toggleGps(false);
                      await _toggleCamera(false);
                      await ctrl.stopMissionRunner();
                    } else {
                      await ctrl.startMissionRunner();
                      await _toggleGps(true);
                    }
                  },
                  icon: Icon(
                    state.missionRunning
                        ? Icons.stop_rounded
                        : Icons.play_arrow_outlined,
                    size: 18,
                  ),
                  label: Text(
                    state.missionRunning ? 'Stop Mission' : 'Start Mission',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        state.missionRunning ? AppColors.danger : Colors.white,
                    foregroundColor: state.missionRunning
                        ? Colors.white
                        : AppColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Live Drift Alert Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDrifting ? AppColors.dangerSoft : AppColors.mintSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  isDrifting ? AppColors.dangerBorder : AppColors.mintBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isDrifting
                    ? Icons.warning_amber_rounded
                    : Icons.check_circle_outline_rounded,
                color: isDrifting ? AppColors.danger : AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isDrifting
                          ? 'Live Drift · Escalating Levers'
                          : 'Live Drift · On track',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color:
                            isDrifting ? AppColors.danger : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      state.missionRunning
                          ? state.driftAssessment.message
                          : 'Start a mission to monitor drift.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        const Text(
          'Live knobs',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),

        // 2x2 Live Knobs Grid
        Row(
          children: [
            Expanded(
              child: _KnobCard(
                label: 'Brightness',
                value: '${(state.activeBrightness * 100).round()}%',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KnobCard(
                label: 'GPS mode',
                value: state.gpsDistanceFilterMeters == 0
                    ? 'High accuracy'
                    : 'Balanced (${state.gpsDistanceFilterMeters}m)',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _KnobCard(
                label: 'Video quality',
                value: state.videoPreset.label,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KnobCard(
                label: 'Sync paused',
                value: state.syncDeferred ? 'Yes' : 'No',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Device Tests Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Device tests',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _TestButton(
                        icon: Icons.my_location_rounded,
                        label:
                            state.gpsRunnerActive ? 'Stop GPS' : 'GPS Test',
                        active: state.gpsRunnerActive,
                        onTap: () => _toggleGps(!state.gpsRunnerActive),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _TestButton(
                        icon: Icons.videocam_outlined,
                        label: state.cameraRunnerActive
                            ? 'Stop Cam'
                            : 'Camera Test',
                        active: state.cameraRunnerActive,
                        onTap: () => _toggleCamera(!state.cameraRunnerActive),
                      ),
                    ),
                  ],
                ),
                if (_gpsCoords != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'GPS: $_gpsCoords',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 165,
                    width: double.infinity,
                    color: AppColors.darkSurface,
                    child: _buildCameraBox(state),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCameraBox(TwinState state) {
    if (state.cameraPreviewPaused && state.cameraRunnerActive) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pause_circle_outline,
                  color: AppColors.mintText, size: 32),
              SizedBox(height: 8),
              Text(
                'Viewfinder paused to save ~0.38 W',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    if (_cameraController != null && _cameraController!.value.isInitialized) {
      return CameraPreview(_cameraController!);
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.center_focus_weak_rounded,
            color: Colors.white.withValues(alpha: 0.45),
            size: 34,
          ),
          const SizedBox(height: 8),
          Text(
            _cameraNote ?? 'Camera preview · inactive',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(int totalSeconds) {
    final hrs = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final mins = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$hrs:$mins:$secs';
  }
}

class _KnobCard extends StatelessWidget {
  const _KnobCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.pillTrack.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TestButton extends StatelessWidget {
  const _TestButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: active ? AppColors.darkSurface : AppColors.mintSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? Colors.white : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
