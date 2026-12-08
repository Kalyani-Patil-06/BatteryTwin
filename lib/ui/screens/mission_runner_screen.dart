import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/models/mission_contract.dart';
import '../../core/state/twin_controller.dart';
import '../../core/twin/experiment_protocol.dart';
import '../../main.dart';
import '../widgets/section_header.dart';
import 'mission_receipt_screen.dart';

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
      if (!mounted) {
        await controller.dispose();
        return;
      }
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
    final activeRecorderCtrl = ctrl.activeVideoController;

    final elapsedFormatted = _formatDuration(
      state.experimentRunning
          ? state.experimentElapsedSeconds
          : state.missionElapsedSeconds,
    );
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          state.missionRunning || state.experimentRunning
                              ? Icons.bolt_rounded
                              : Icons.hourglass_bottom_rounded,
                          size: 13,
                          color: AppColors.mintText,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          state.experimentRunning
                              ? 'Experiment (${state.selectedExperimentArm.shortCode})'
                              : (state.missionRunning ? 'Active' : 'Standby'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.mintText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Segs: ${state.recordingSegmentCount} • ${state.recordingQualityLabel}',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ],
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
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: state.experimentRunning
                          ? null
                          : () async {
                              if (state.missionRunning) {
                                await _toggleGps(false);
                                final receipt = await ctrl.stopMissionRunner();
                                if (!context.mounted) return;
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        MissionReceiptScreen(receipt: receipt),
                                  ),
                                );
                              } else {
                                await _toggleCamera(false);
                                final recErr =
                                    await ctrl.startMissionRunner(recordVideo: true);
                                await _toggleGps(true);
                                if (recErr != null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Video recording note: $recErr'),
                                    ),
                                  );
                                }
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
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: state.missionRunning
                            ? AppColors.danger
                            : Colors.white,
                        foregroundColor: state.missionRunning
                            ? Colors.white
                            : AppColors.textPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        await _toggleGps(false);
                        await _toggleCamera(false);
                        final receipt = await ctrl.triggerShutdownGuard(
                          reason: 'Test Guard triggered manually.',
                        );
                        if (!context.mounted) return;
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MissionReceiptScreen(receipt: receipt),
                          ),
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.darkSurfaceMuted,
                        foregroundColor: AppColors.mintText,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Test Guard',
                        style: TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (state.lastGuardMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.mintSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.mintBorder),
              ),
              child: Text(
                state.lastGuardMessage!,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary),
              ),
            ),
          ),

        // Live Drift Alert Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDrifting ? AppColors.dangerSoft : AppColors.mintSoft,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDrifting ? AppColors.dangerBorder : AppColors.mintBorder,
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
                        color: isDrifting ? AppColors.danger : AppColors.primary,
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
          'Live knobs & queues',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 10),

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
                label: 'Video segment',
                value: state.recordingQualityLabel,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _KnobCard(
                label: 'Sync queue',
                value:
                    '${state.syncDeferred ? "Paused" : "Active"} • ${state.syncQueueDepth} queued (${state.syncOldestAgeSeconds}s) • ${state.syncCompletedCount} sent',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Recording & Sync Toggles
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: [
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Delete recordings after mission',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: state.deleteRecordingsAfterMission,
                  onChanged: ctrl.setDeleteRecordingsAfterMission,
                ),
                const Divider(height: 1, color: AppColors.cardBorder),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Pause background sync (defer transfers)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: state.syncDeferred,
                  onChanged: state.experimentRunning
                      ? null
                      : ctrl.setManualSyncDeferred,
                ),
                const Divider(height: 1, color: AppColors.cardBorder),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Use local loopback for synthetic sync (zero internet)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: state.syncUseLoopback,
                  onChanged: ctrl.setSyncUseLoopback,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // WP-4 Live A/B Experiment Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Live A/B experiment',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Next: ${state.experimentStats.suggestedNextArm.shortCode}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Scripted B0=70% screen, GPS, MP4 segments, 60s sync.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Arm A · Unmanaged',
                            style: TextStyle(fontSize: 11.5)),
                        selected: state.selectedExperimentArm ==
                            ExperimentArm.armAUnmanaged,
                        onSelected: state.experimentRunning
                            ? null
                            : (_) => ctrl.setSelectedExperimentArm(
                                ExperimentArm.armAUnmanaged),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Arm B · BatteryTwin',
                            style: TextStyle(fontSize: 11.5)),
                        selected: state.selectedExperimentArm ==
                            ExperimentArm.armBBatteryTwin,
                        onSelected: state.experimentRunning
                            ? null
                            : (_) => ctrl.setSelectedExperimentArm(
                                ExperimentArm.armBBatteryTwin),
                      ),
                    ),
                  ],
                ),
                if (state.selectedExperimentArm ==
                    ExperimentArm.armBBatteryTwin) ...[
                  const SizedBox(height: 6),
                  Text(
                    state.policyPlan.selectedLevers.isEmpty
                        ? '0 levers planned at ${state.effectiveStartingSoc.round()}% SOC — tighten Charger ETA / durations on Plan tab so Arm B saves power.'
                        : 'Arm B will apply ${state.policyPlan.selectedLevers.length} planned lever(s) (+${state.policyPlan.totalMinutesGained.round()} min est.).',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: state.policyPlan.selectedLevers.isEmpty
                          ? AppColors.danger
                          : AppColors.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Run duration',
                        style: TextStyle(
                            fontSize: 12.5, color: AppColors.textSecondary)),
                    Text('${state.experimentDurationMinutes} min',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ],
                ),
                Slider(
                  value: state.experimentDurationMinutes.toDouble(),
                  min: 10,
                  max: 60,
                  divisions: 10,
                  onChanged: state.experimentRunning
                      ? null
                      : (v) => ctrl.setExperimentDurationMinutes(v.round()),
                ),
                const Text(
                  'Pre-flight protocol (required)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                ...state.preflight.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Icon(
                          item.passed
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 15,
                          color:
                              item.passed ? AppColors.primary : AppColors.danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${item.title}: ${item.detail}',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: item.passed
                                  ? AppColors.textSecondary
                                  : AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: state.userConfirmedNoHeavyApps,
                  onChanged: state.experimentRunning
                      ? null
                      : (v) => ctrl.setUserConfirmedNoHeavyApps(v ?? false),
                  title: const Text(
                    'Confirm no other heavy apps are open',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: state.experimentRunning
                        ? () async {
                            await _toggleGps(false);
                            await ctrl.stopExperimentRun();
                          }
                        : (state.preflight.allPassed && !state.missionRunning
                            ? () async {
                                await _toggleCamera(false);
                                await _toggleGps(true);
                                final err = await ctrl.startExperimentRun();
                                if (err != null) {
                                  await _toggleGps(false);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(err)),
                                  );
                                }
                              }
                            : null),
                    style: FilledButton.styleFrom(
                      backgroundColor: state.experimentRunning
                          ? AppColors.danger
                          : AppColors.darkSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      state.experimentRunning
                          ? 'Stop Experiment & Save'
                          : 'Start ${state.selectedExperimentArm.shortCode} Run',
                    ),
                  ),
                ),
              ],
            ),
          ),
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
                        label: state.gpsRunnerActive ? 'Stop GPS' : 'GPS Test',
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
                    child: _buildCameraBox(state, activeRecorderCtrl),
                  ),
                ),
                if (state.missionReceipts.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MissionReceiptScreen(
                            receipt: state.missionReceipts.first,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: const Text('View Latest Mission Receipt'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCameraBox(
    TwinState state,
    CameraController? recorderCtrl,
  ) {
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

    final ctrlToShow = (recorderCtrl != null && recorderCtrl.value.isInitialized)
        ? recorderCtrl
        : _cameraController;
    if (ctrlToShow != null && ctrlToShow.value.isInitialized) {
      return CameraPreview(ctrlToShow);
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
              fontSize: 14,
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
