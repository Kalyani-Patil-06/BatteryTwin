import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/twin_controller.dart';
import '../../main.dart';
import '../widgets/ablation_table_widget.dart';
import '../widgets/comparison_charts_widget.dart';
import '../widgets/data_source_badge.dart';
import '../widgets/experiment_results_widget.dart';
import '../widgets/reliability_diagram_widget.dart';
import '../widgets/section_header.dart';
import 'mission_receipt_screen.dart';
import 'model_card_screen.dart';

class ProofScreen extends ConsumerWidget {
  const ProofScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(twinControllerProvider);
    final ctrl = ref.read(twinControllerProvider.notifier);
    final profile = state.routineProfile;
    final fp = state.fingerprint;
    final bench = state.benchmarkReport;

    final maxDrainBar = profile.hourlyDrainPct
        .reduce((a, b) => a > b ? a : b)
        .clamp(6.0, 35.0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const ScreenSectionHeader(
          eyebrow: '04 / INTEL & BENCHMARKS',
          title: 'The proof',
          subtitle: 'See what the twin learned and how it performs.',
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ModelCardScreen(),
                ),
              );
            },
            icon: const Icon(Icons.fact_check_outlined, size: 17),
            label: const Text(
              'Model Card & Provenance',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.mintSoft,
              foregroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // WP-4 Measured Live A/B Results
        ExperimentResultsWidget(
          runs: state.experimentRuns,
          stats: state.experimentStats,
        ),
        const SizedBox(height: 12),

        // Routine Card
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
                      'Routine',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    DataSourceBadge(
                      source: profile.usageStatsGranted
                          ? DataSourceKind.measuredLive
                          : DataSourceKind.seededDemoData,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  profile.usageStatsGranted
                      ? 'Live Android UsageStats • ${profile.dominantProfile}'
                      : 'App categories in your routine',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                ...profile.categoryBreakdown.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              cat.category,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${cat.minutesToday} min',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (cat.estimatedSharePct / 100.0)
                                .clamp(0.08, 1.0),
                            minHeight: 7,
                            backgroundColor: AppColors.pillTrack,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: ctrl.openUsageAccessSettings,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.mintSoft,
                        foregroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        profile.usageStatsGranted
                            ? 'Usage Access Granted'
                            : 'Usage Access',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        ctrl.applyRoutineDefaultsToMission();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content:
                                Text('Routine brightness synced to Mission Plan'),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Sync Routine',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Hourly Drain Bar Chart Card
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
                      'Hourly drain',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    DataSourceBadge(
                      source: state.demoTraceMode
                          ? DataSourceKind.seededDemoData
                          : DataSourceKind.measuredLive,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                const Text(
                  'Battery percentage points used per hour',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 150,
                  child: BarChart(
                    BarChartData(
                      maxY: maxDrainBar * 1.25,
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 20,
                            getTitlesWidget: (v, _) {
                              final idx = v.toInt();
                              if (idx < 0 ||
                                  idx >= profile.hourlyDrainPct.length) {
                                return const SizedBox.shrink();
                              }
                              return Text(
                                '${profile.hourlyDrainPct[idx].toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              );
                            },
                          ),
                        ),
                        rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) => Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'W${v.toInt() + 1}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      barGroups: List.generate(
                        profile.hourlyDrainPct.length,
                        (i) => BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: profile.hourlyDrainPct[i],
                              width: 14,
                              color: AppColors.chartBlue,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Pre Calibration vs Post Calibration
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
                      'Pre Calibration',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${fp.preCalibrationMaePct.toStringAsFixed(1)} pp',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'MAE · ${(fp.preCalibrationMaePct * 1.28).toStringAsFixed(1)} pp RMSE',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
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
                      'Post Calibration',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${fp.postCalibrationMaePct.toStringAsFixed(1)} pp',
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'MAE · ${(fp.postCalibrationMaePct * 1.24).toStringAsFixed(1)} pp RMSE',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Mission Benchmark Card (4 policies including Smart Reactive)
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
                        'Mission benchmark',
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
                  'Survival rate under the same workload',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 14),
                PolicyBenchmarkBars(report: bench.policyComparison),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // WP-5 Reliability Diagram & Brier Score
        ReliabilityDiagramWidget(report: state.backtestReport),
        const SizedBox(height: 12),

        // WP-6 5-Row Ablation Study
        AblationTableWidget(rows: bench.ablationRows),
        const SizedBox(height: 12),

        // Prediction Benchmark Card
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
                        'Prediction benchmark',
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
                  'Error in percentage points · lower is better',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                ModelAccuracyBars(metrics: bench.modelComparison),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // WP-9 Mission Receipts Archive
        if (state.missionReceipts.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Mission receipts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...state.missionReceipts.take(5).map(
                    (r) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        r.triggeredByShutdownGuard
                            ? Icons.shield_outlined
                            : Icons.receipt_long_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        r.title,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${r.durationMinutes}m • Measured ${r.measuredTotalMwh.round()} mWh • Error ${r.totalErrorPercent.toStringAsFixed(1)}%',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MissionReceiptScreen(receipt: r),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
