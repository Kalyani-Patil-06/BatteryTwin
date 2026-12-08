import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/twin/backtest_runner.dart';
import '../../main.dart';
import 'data_source_badge.dart';

class ReliabilityDiagramWidget extends StatelessWidget {
  const ReliabilityDiagramWidget({super.key, required this.report});

  final BacktestReport report;

  @override
  Widget build(BuildContext context) {
    final twinSpots = report.twinBins
        .map((b) => FlSpot(b.meanPredicted * 100, b.observedRate * 100))
        .toList();

    final measuredSpots = report.measuredPoints
        .map((pt) => FlSpot(pt.$1 * 100, pt.$2 * 100))
        .toList();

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
                    'Calibration backtest',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                DataSourceBadge(
                  source: DataSourceKind.simulatedCalibratedTwin,
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'Simulated ground truth with perturbed device parameters.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 185,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: 100,
                  minY: 0,
                  maxY: 100,
                  gridData: FlGridData(
                    show: true,
                    horizontalInterval: 25,
                    verticalInterval: 25,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.cardBorder,
                      strokeWidth: 1,
                    ),
                    getDrawingVerticalLine: (_) => const FlLine(
                      color: AppColors.cardBorder,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 34,
                        interval: 25,
                        getTitlesWidget: (v, _) => Text(
                          '${v.toInt()}%',
                          style: const TextStyle(
                              fontSize: 10, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 25,
                        getTitlesWidget: (v, _) => Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${v.toInt()}%',
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                  lineBarsData: [
                    // Perfect calibration diagonal y = x
                    LineChartBarData(
                      spots: const [FlSpot(0, 0), FlSpot(100, 100)],
                      color: Colors.black26,
                      barWidth: 1.5,
                      dashArray: [5, 4],
                      dotData: const FlDotData(show: false),
                    ),
                    // Twin reliability curve
                    if (twinSpots.isNotEmpty)
                      LineChartBarData(
                        spots: twinSpots,
                        color: AppColors.primary,
                        barWidth: 2.6,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (_, _, _, _) =>
                              FlDotCirclePainter(
                            radius: 3.5,
                            color: AppColors.primary,
                            strokeWidth: 1,
                            strokeColor: Colors.white,
                          ),
                        ),
                      ),
                    // Real WP-4 measured points (separate markers)
                    if (measuredSpots.isNotEmpty)
                      LineChartBarData(
                        spots: measuredSpots,
                        color: Colors.transparent,
                        barWidth: 0,
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (_, _, _, _) =>
                              FlDotCirclePainter(
                            radius: 5,
                            color: AppColors.danger,
                            strokeWidth: 1.5,
                            strokeColor: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Brier Score (lower is better, n=${report.missionCount}): '
              'Twin ${report.twinBrier.toStringAsFixed(3)} · '
              'Prior ${report.priorBrier.toStringAsFixed(3)} · '
              'Moving Avg ${report.movingAvgBrier.toStringAsFixed(3)}',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
