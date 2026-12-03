import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/models/forecast_result.dart';
import '../../main.dart';

class FanChartWidget extends StatelessWidget {
  const FanChartWidget({
    super.key,
    required this.baseline,
    required this.optimized,
    required this.chargerMinute,
    required this.requiredReservePct,
    this.timeWarpMinute,
  });

  final ForecastResult baseline;
  final ForecastResult optimized;
  final int chargerMinute;
  final double requiredReservePct;
  final int? timeWarpMinute;

  @override
  Widget build(BuildContext context) {
    final maxX = chargerMinute.toDouble();
    final baseP50 = _spots(baseline.timeline, (p) => p.p50);
    final optP10 = _spots(optimized.timeline, (p) => p.p10);
    final optP50 = _spots(optimized.timeline, (p) => p.p50);
    final optP90 = _spots(optimized.timeline, (p) => p.p90);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 190,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: maxX,
              minY: 0,
              maxY: 100,
              gridData: FlGridData(
                show: true,
                horizontalInterval: 25,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => const FlLine(
                  color: AppColors.cardBorder,
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: 25,
                    getTitlesWidget: (v, _) => Text(
                      v == 100 ? '100%' : '${v.toInt()}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    interval: (chargerMinute / 2).roundToDouble().clamp(15, 90),
                    getTitlesWidget: (v, _) {
                      final m = v.toInt();
                      final label = m == 0 ? 'Now' : '${m}m';
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          label,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: requiredReservePct,
                    color: AppColors.danger.withValues(alpha: 0.6),
                    strokeWidth: 1.2,
                    dashArray: [5, 4],
                  ),
                ],
                verticalLines: [
                  VerticalLine(
                    x: chargerMinute.toDouble(),
                    color: AppColors.primary.withValues(alpha: 0.7),
                    strokeWidth: 1.5,
                    dashArray: [5, 4],
                  ),
                  if (timeWarpMinute != null && timeWarpMinute! > 0)
                    VerticalLine(
                      x: timeWarpMinute!.toDouble().clamp(0, maxX),
                      color: AppColors.darkSurface,
                      strokeWidth: 1.8,
                    ),
                ],
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: optP10,
                  isCurved: true,
                  color: Colors.transparent,
                  barWidth: 0,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: optP90,
                  isCurved: true,
                  color: Colors.transparent,
                  barWidth: 0,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: baseP50,
                  isCurved: true,
                  color: AppColors.danger,
                  barWidth: 2.2,
                  dotData: const FlDotData(show: false),
                ),
                LineChartBarData(
                  spots: optP50,
                  isCurved: true,
                  color: AppColors.primary,
                  barWidth: 2.8,
                  dotData: const FlDotData(show: false),
                ),
              ],
              betweenBarsData: [
                BetweenBarsData(
                  fromIndex: 0,
                  toIndex: 1,
                  color: AppColors.primary.withValues(alpha: 0.14),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendItem(
              color: AppColors.danger,
              label: 'Unmanaged',
            ),
            _LegendItem(
              color: AppColors.primary,
              label: 'BatteryTwin',
            ),
            _LegendItem(
              color: AppColors.primary.withValues(alpha: 0.28),
              label: '10–90% band',
              isBand: true,
            ),
            _LegendItem(
              color: AppColors.danger.withValues(alpha: 0.6),
              label: '${requiredReservePct.round()}% Reserve',
              isDashed: true,
            ),
            _LegendItem(
              color: AppColors.primary,
              label: 'Charger ETA',
              isDashed: true,
            ),
          ],
        ),
      ],
    );
  }

  List<FlSpot> _spots(
    List<TimeSeriesPoint> points,
    double Function(TimeSeriesPoint) yPick,
  ) {
    return points
        .map((p) => FlSpot(p.minute.toDouble(), yPick(p).clamp(0, 100)))
        .toList();
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.isBand = false,
    this.isDashed = false,
  });

  final Color color;
  final String label;
  final bool isBand;
  final bool isDashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isBand)
          Container(
            width: 12,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          )
        else if (isDashed)
          Text(
            '-- ',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          )
        else
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
