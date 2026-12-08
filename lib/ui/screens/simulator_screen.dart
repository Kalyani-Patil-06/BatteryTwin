import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/lever_action.dart';
import '../../core/models/mission_contract.dart';
import '../../core/state/twin_controller.dart';
import '../../main.dart';
import '../widgets/data_source_badge.dart';
import '../widgets/fan_chart_widget.dart';
import '../widgets/lever_waterfall_widget.dart';
import '../widgets/section_header.dart';

class SimulatorScreen extends ConsumerWidget {
  const SimulatorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(twinControllerProvider);
    final ctrl = ref.read(twinControllerProvider.notifier);
    final contract = state.contract;
    final plan = state.policyPlan;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const ScreenSectionHeader(
          eyebrow: '02 / WHAT-IF SIMULATOR',
          title: 'Plan a mission',
          subtitle: 'See which changes get you to a charger.',
        ),
        const SizedBox(height: 16),

        // Mission Setup Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Mission setup',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _PresetChip(
                      label: '90m Nav+Cam+Video',
                      selected: contract.id == 'demo_nav_cam_video',
                      onTap: () =>
                          ctrl.updateContract(MissionContract.hackathonDemo()),
                    ),
                    _PresetChip(
                      label: '120m Travel',
                      selected: contract.id == 'travel_mix_120',
                      onTap: () =>
                          ctrl.updateContract(MissionContract.travelMix()),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Start %
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      state.demoTraceMode ? 'Start %' : 'Live Start %',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary),
                    ),
                    Text(
                      '${state.effectiveStartingSoc.round()}%',
                      style: const TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: state.effectiveStartingSoc.clamp(15, 95),
                  min: 15,
                  max: 95,
                  divisions: 16,
                  onChanged: state.demoTraceMode
                      ? ctrl.setSimulatedStartSoc
                      : (v) {
                          ctrl.toggleDemoTraceMode(true);
                          ctrl.setSimulatedStartSoc(v);
                        },
                ),

                // Charger ETA (Manual vs Learned)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Charger ETA',
                      style: TextStyle(
                          fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (state.seededChargerHistory)
                            const DataSourceBadge(
                              source: DataSourceKind.seededDemoData,
                            ),
                          Text(
                            state.useLearnedCharger &&
                                    state.chargerDistribution.hasSufficientHistory
                                ? 'Learned (${state.chargerDistribution.peakClockLabel})'
                                : '${contract.chargerAvailableAtMinute} min',
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!state.useLearnedCharger ||
                    !state.chargerDistribution.hasSufficientHistory)
                  Slider(
                    value: contract.chargerAvailableAtMinute
                        .clamp(60, 240)
                        .toDouble(),
                    min: 60,
                    max: 240,
                    divisions: 18,
                    onChanged: (v) => ctrl.updateContract(
                      contract.copyWith(chargerAvailableAtMinute: v.round()),
                      debounced: true,
                    ),
                  ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.pillTrack,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MiniChoice(
                            label: 'Manual',
                            selected: !state.useLearnedCharger,
                            onTap: () => ctrl.toggleLearnedCharger(false),
                          ),
                          _MiniChoice(
                            label: 'Learned',
                            selected: state.useLearnedCharger,
                            onTap: () => ctrl.toggleLearnedCharger(true),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Seeded demo history',
                          style: TextStyle(
                              fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                        Switch(
                          value: state.seededChargerHistory,
                          onChanged: ctrl.toggleSeededChargerHistory,
                        ),
                      ],
                    ),
                  ],
                ),
                if (state.useLearnedCharger)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      state.chargerDistribution.hasSufficientHistory
                          ? 'Learned: you usually plug in around ${state.chargerDistribution.peakClockLabel} (${state.chargerDistribution.observedPlugIns} transitions).'
                          : 'Not enough history yet (${state.chargerDistribution.observedPlugIns}/5 plug-ins) — using slider fallback.',
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),

                const SizedBox(height: 6),
                // Editable activity segments
                ...List.generate(contract.segments.length, (idx) {
                  final seg = contract.segments[idx];
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            seg.activity.label,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        _StepperButton(
                          icon: Icons.remove,
                          onTap: seg.durationMinutes > 10
                              ? () => _adjustSegment(ctrl, contract, idx, -5)
                              : null,
                        ),
                        SizedBox(
                          width: 60,
                          child: Text(
                            '${seg.durationMinutes} min',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _StepperButton(
                          icon: Icons.add,
                          onTap: () => _adjustSegment(ctrl, contract, idx, 5),
                        ),
                      ],
                    ),
                  );
                }),

                const Divider(height: 20, color: AppColors.cardBorder),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Min Video',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: AppColors.pillTrack,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          _MiniChoice(
                            label: '720p',
                            selected: contract.constraints.minVideoResolution ==
                                VideoResolutionPreset.p720,
                            onTap: () => ctrl.updateContract(
                              contract.copyWith(
                                constraints: contract.constraints.copyWith(
                                  minVideoResolution:
                                      VideoResolutionPreset.p720,
                                ),
                              ),
                            ),
                          ),
                          _MiniChoice(
                            label: '1080p',
                            selected: contract.constraints.minVideoResolution ==
                                VideoResolutionPreset.p1080,
                            onTap: () => ctrl.updateContract(
                              contract.copyWith(
                                constraints: contract.constraints.copyWith(
                                  minVideoResolution:
                                      VideoResolutionPreset.p1080,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Side-by-side Scenario A vs Scenario B
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.dangerSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.dangerBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SCENARIO A',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Unmanaged',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${plan.baselineForecast.successPercent}%',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'No adjustments',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.mintSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.mintBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SCENARIO B',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'BatteryTwin',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${plan.optimizedForecast.successPercent}%',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                        height: 1.0,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '+${plan.totalMinutesGained.round()} min estimated',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Survival Forecast Card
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
                      'Survival forecast',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (state.timeWarpPlaying)
                      Text(
                        '+${state.timeWarpMinute}m',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        state.isForecastUpdating
                            ? 'Updating Monte Carlo rollouts...'
                            : 'Battery remaining to charger',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const DataSourceBadge(
                      source: DataSourceKind.simulatedCalibratedTwin,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                FanChartWidget(
                  baseline: plan.baselineForecast,
                  optimized: plan.optimizedForecast,
                  chargerMinute: contract.chargerAvailableAtMinute,
                  requiredReservePct: contract.requiredEndSocPercent,
                  timeWarpMinute:
                      state.timeWarpPlaying || state.timeWarpMinute > 0
                          ? state.timeWarpMinute
                          : null,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonal(
                      onPressed: state.timeWarpPlaying
                          ? ctrl.stopTimeWarpReplay
                          : ctrl.startTimeWarpReplay,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mintSoft,
                        foregroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        state.timeWarpPlaying ? 'Stop Replay' : '30s Time-Warp',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 12.5),
                      ),
                    ),
                    GestureDetector(
                      onTap: () =>
                          ctrl.toggleSurpriseDrift(!state.surpriseDriftInjected),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: state.surpriseDriftInjected
                              ? AppColors.dangerSoft
                              : AppColors.pillTrack,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: state.surpriseDriftInjected
                                ? AppColors.dangerBorder
                                : Colors.transparent,
                          ),
                        ),
                        child: Text(
                          state.surpriseDriftInjected
                              ? 'Inject Drift: On'
                              : 'Inject Drift: Off',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: state.surpriseDriftInjected
                                ? AppColors.danger
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Lever Waterfall Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Lever waterfall',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    DataSourceBadge(
                      source: DataSourceKind.simulatedCalibratedTwin,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  'Estimated extra time, step by step',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                LeverWaterfallWidget(selectedLevers: plan.selectedLevers),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Android Advisory Cards
        ...plan.advisoryLevers.map(
          (adv) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          adv.type == LeverType.advisorySwitch4g
                              ? 'Network'
                              : 'Battery Saver',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.mintSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Android',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      adv.description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () {
                        if (adv.type == LeverType.advisorySwitch4g) {
                          ctrl.openNetworkSettings();
                        } else {
                          ctrl.openBatterySaverSettings();
                        }
                      },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Open settings',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.north_east_rounded,
                              size: 14, color: AppColors.primary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _adjustSegment(
    TwinController ctrl,
    MissionContract contract,
    int idx,
    int delta,
  ) {
    final list = List<MissionSegment>.from(contract.segments);
    list[idx] = list[idx].copyWith(
      durationMinutes: (list[idx].durationMinutes + delta).clamp(5, 120),
    );
    ctrl.updateContract(contract.copyWith(segments: list), debounced: true);
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.darkSurface : AppColors.pillTrack,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: AppColors.pillTrack,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 16,
          color: onTap == null ? Colors.black26 : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _MiniChoice extends StatelessWidget {
  const _MiniChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.darkSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
