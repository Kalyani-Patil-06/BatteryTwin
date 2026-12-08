import 'package:flutter/material.dart';

import '../../core/twin/experiment_runner.dart';
import '../../main.dart';
import 'data_source_badge.dart';

class ExperimentResultsWidget extends StatelessWidget {
  const ExperimentResultsWidget({
    super.key,
    required this.runs,
    required this.stats,
  });

  final List<ExperimentRunSummary> runs;
  final ExperimentComparisonStats stats;

  @override
  Widget build(BuildContext context) {
    final maxMwh = [
      stats.armA.meanEnergyMwh + stats.armA.sdEnergyMwh,
      stats.armB.meanEnergyMwh + stats.armB.sdEnergyMwh,
      100.0,
    ].reduce((a, b) => a > b ? a : b);

    return Card(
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
                    'Live A/B experiment',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                DataSourceBadge(source: DataSourceKind.measuredLive),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Alternating A/B/A/B runs • Next recommended: ${stats.suggestedNextArm.shortCode}',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            if (stats.isPreliminary)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  runs.isEmpty
                      ? 'Preliminary: 0 measured runs recorded yet. Start scripted A/B runs on the Runner tab (target ≥3 runs/arm).'
                      : 'Preliminary result (${stats.armA.count} Arm A, ${stats.armB.count} Arm B — minimum 3 runs per arm recommended).',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF92400E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (runs.isNotEmpty) ...[
              const SizedBox(height: 12),
              if (stats.armA.count > 0 && stats.armB.count > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    'Measured energy saved: ${stats.percentEnergySaved.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: stats.percentEnergySaved >= 0
                          ? AppColors.primary
                          : AppColors.danger,
                    ),
                  ),
                ),
              _ErrorBarRow(
                label: 'Arm A (Unmanaged, n=${stats.armA.count})',
                mean: stats.armA.meanEnergyMwh,
                sd: stats.armA.sdEnergyMwh,
                maxVal: maxMwh,
                color: AppColors.danger,
              ),
              const SizedBox(height: 10),
              _ErrorBarRow(
                label: 'Arm B (BatteryTwin, n=${stats.armB.count})',
                mean: stats.armB.meanEnergyMwh,
                sd: stats.armB.sdEnergyMwh,
                maxVal: maxMwh,
                color: AppColors.primary,
              ),
              const Divider(height: 20, color: AppColors.cardBorder),
              const Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text('Arm',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Text('mWh',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Text('Comfort',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)),
                  ),
                  Expanded(
                    child: Text('End %',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...runs.take(8).map(
                (r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text(
                          '${r.arm.shortCode} (${r.durationMinutes}m${r.levelFallbackWarning ? '*' : ''})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          r.energyMwh.round().toString(),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          r.comfortScore.toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${r.endSoc}%',
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (runs.any((r) => r.levelFallbackWarning))
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text(
                    '* Used 1%-level fallback (no coulomb counter); longer runs recommended.',
                    style: TextStyle(
                        fontSize: 10.5, color: AppColors.textSecondary),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ErrorBarRow extends StatelessWidget {
  const _ErrorBarRow({
    required this.label,
    required this.mean,
    required this.sd,
    required this.maxVal,
    required this.color,
  });

  final String label;
  final double mean;
  final double sd;
  final double maxVal;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final safeMax = maxVal <= 0 ? 1.0 : maxVal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            Text(
              '${mean.round()} ± ${sd.round()} mWh',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
        const SizedBox(height: 5),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final barW = ((mean / safeMax) * w).clamp(4.0, w);
            final loX = (((mean - sd).clamp(0.0, safeMax) / safeMax) * w);
            final hiX = (((mean + sd).clamp(0.0, safeMax) / safeMax) * w);
            return SizedBox(
              height: 14,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 8,
                    width: w,
                    decoration: BoxDecoration(
                      color: AppColors.pillTrack,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Container(
                    height: 8,
                    width: barW,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  if (sd > 0)
                    Positioned(
                      left: loX,
                      width: (hiX - loX).clamp(2.0, w),
                      child: Container(
                        height: 2.2,
                        color: AppColors.darkSurface,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
