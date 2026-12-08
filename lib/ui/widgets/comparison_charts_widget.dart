import 'package:flutter/material.dart';

import '../../core/twin/benchmark_runner.dart';
import '../../main.dart';

class PolicyBenchmarkBars extends StatelessWidget {
  const PolicyBenchmarkBars({super.key, required this.report});

  final PolicyComparisonReport report;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (
        'Unmanaged',
        report.unmanaged.successPercent,
        AppColors.danger,
        '${report.unmanaged.medianTimeToCutoffMinutes.round()} min',
      ),
      (
        '20% Saver',
        report.conventional.successPercent,
        AppColors.saverBlue,
        '${report.conventional.medianTimeToCutoffMinutes.round()} min',
      ),
      (
        'Smart Reactive',
        report.smartReactive.successPercent,
        const Color(0xFFD97706),
        '${report.smartReactive.medianTimeToCutoffMinutes.round()} min',
      ),
      (
        'BatteryTwin',
        report.batteryTwin.successPercent,
        AppColors.primary,
        '${report.batteryTwin.medianTimeToCutoffMinutes.round()} min',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...rows.map((r) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      r.$1,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      '${r.$2}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: r.$3,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: (r.$2 / 100.0).clamp(0.05, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.pillTrack,
                    valueColor: AlwaysStoppedAnimation<Color>(r.$3),
                  ),
                ),
              ],
            ),
          );
        }),
        const Divider(height: 18, color: AppColors.cardBorder),
        const Row(
          children: [
            Expanded(
              flex: 2,
              child: Text('Strategy',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Text('Survival',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Text('Runtime',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...rows.map((r) {
          final isTwin = r.$1 == 'BatteryTwin';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    r.$1,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isTwin ? FontWeight.w700 : FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${r.$2}%',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isTwin ? AppColors.primary : AppColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    r.$4,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class ModelAccuracyBars extends StatelessWidget {
  const ModelAccuracyBars({super.key, required this.metrics});

  final List<ModelAccuracyMetrics> metrics;

  @override
  Widget build(BuildContext context) {
    final maxErr = metrics
        .map((m) => m.rmsePct)
        .reduce((a, b) => a > b ? a : b)
        .clamp(3.0, 25.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            _DotLegend(color: AppColors.darkSurface, label: 'MAE'),
            SizedBox(width: 12),
            _DotLegend(color: Color(0xFF1A9D7C), label: 'RMSE'),
          ],
        ),
        const SizedBox(height: 10),
        ...metrics.map((m) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.modelName,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (m.maePct / maxErr).clamp(0.05, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.pillTrack,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.darkSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (m.rmsePct / maxErr).clamp(0.05, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.pillTrack,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF1A9D7C),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
        const Divider(height: 16, color: AppColors.cardBorder),
        const Row(
          children: [
            Expanded(
              flex: 2,
              child: Text('Model',
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Text('MAE',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: Text('RMSE',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...metrics.map((m) {
          final isTwin = m.modelName.contains('Twin');
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: Text(
                    m.modelName,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isTwin ? FontWeight.w700 : FontWeight.w500,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    m.maePct.toStringAsFixed(1),
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isTwin ? AppColors.primary : AppColors.textPrimary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    m.rmsePct.toStringAsFixed(1),
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _DotLegend extends StatelessWidget {
  const _DotLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
