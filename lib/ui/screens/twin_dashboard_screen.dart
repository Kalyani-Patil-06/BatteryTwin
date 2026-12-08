import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/twin_controller.dart';
import '../../main.dart';
import '../widgets/data_source_badge.dart';
import '../widgets/section_header.dart';

class TwinDashboardScreen extends ConsumerWidget {
  const TwinDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(twinControllerProvider);
    final ctrl = ref.read(twinControllerProvider.notifier);
    final sample = state.latestSample;
    final fp = state.fingerprint;
    final plan = state.policyPlan;

    final startPct = state.effectiveStartingSoc.round();
    final basePct = plan.baselineForecast.successPercent;
    final optPct = plan.optimizedForecast.successPercent;
    final gainedMin = plan.totalMinutesGained.round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const ScreenSectionHeader(
          eyebrow: '01 / LIVE TWIN',
          title: 'Live Twin',
          subtitle: 'Predictive Battery Intelligence',
        ),
        const SizedBox(height: 16),

        // Segmented toggle: Live Phone | Demo Replay
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.pillTrack,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SegmentPill(
                  label: 'Live Phone',
                  selected: !state.demoTraceMode,
                  onTap: () => ctrl.toggleDemoTraceMode(false),
                ),
              ),
              Expanded(
                child: _SegmentPill(
                  label: 'Demo Replay',
                  selected: state.demoTraceMode,
                  onTap: () => ctrl.toggleDemoTraceMode(true),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Background Sampler row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Background Sampler',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              Switch(
                value: state.foregroundSamplerActive,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.darkSurface,
                onChanged: ctrl.toggleForegroundSampler,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Dark Forest Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.darkSurface,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 68,
                          height: 68,
                          child: CircularProgressIndicator(
                            value: state.effectiveStartingSoc / 100.0,
                            strokeWidth: 6.5,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.14),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.mintText,
                            ),
                          ),
                        ),
                        Text(
                          '$startPct%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BATTERY NOW',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.darkSurfaceMuted,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              sample.isCharging && !state.demoTraceMode
                                  ? Icons.bolt_rounded
                                  : Icons.battery_std_rounded,
                              size: 14,
                              color: AppColors.mintText,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              sample.isCharging && !state.demoTraceMode
                                  ? 'Charging'
                                  : 'Discharging',
                              style: const TextStyle(
                                color: AppColors.mintText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Divider(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.12),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    '$basePct% → $optPct%',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.darkSurfaceMuted,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '+${gainedMin}m',
                      style: const TextStyle(
                        color: AppColors.mintText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Mission Survival',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 6-Tile Telemetry Grid (3x2)
        Row(
          children: [
            Expanded(
              child: _TelemetryTile(
                label: 'Power',
                value: '${sample.powerWatts.toStringAsFixed(1)} W',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TelemetryTile(
                label: 'Current',
                value: sample.currentMa != null
                    ? '${sample.currentMa!.round()} mA'
                    : 'Fallback',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TelemetryTile(
                label: 'Voltage',
                value: '${_formatThousands(sample.voltageMv)} mV',
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _TelemetryTile(
                label: 'Temp',
                value: '${sample.temperatureC.toStringAsFixed(1)} °C',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TelemetryTile(
                label: 'Network',
                value: sample.networkType.label,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _TelemetryTile(
                label: 'Sensor Mode',
                value: state.demoTraceMode
                    ? 'Trace'
                    : (sample.currentMa != null ? 'Fuel Gauge' : 'SOC Delta'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Power Draw Card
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
                      'Power draw',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.mintSoft,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${sample.samplerOverheadPctPerHr.toStringAsFixed(1)}%/hr',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Watts over recent samples',
                        style: TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    DataSourceBadge(
                      source: state.demoTraceMode
                          ? DataSourceKind.seededDemoData
                          : DataSourceKind.measuredLive,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 125,
                  child: LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 6,
                      gridData: FlGridData(
                        show: true,
                        horizontalInterval: 2,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => const FlLine(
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
                        bottomTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            interval: 2,
                            getTitlesWidget: (v, _) => Text(
                              v == 6 ? '6 W' : '${v.toInt()}',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          isCurved: true,
                          color: AppColors.chartBlue,
                          barWidth: 2.3,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(
                            show: true,
                            color: AppColors.chartBlue.withValues(alpha: 0.12),
                          ),
                          spots: List.generate(
                            state.recentSamples.length,
                            (i) => FlSpot(
                              i.toDouble(),
                              state.recentSamples[i].powerWatts.clamp(0.1, 5.8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Battery Fingerprint Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Battery Fingerprint',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'How this phone uses power • ${fp.sourceLabel}',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                _FingerprintLine(
                  label: 'Screen',
                  value: '${fp.fullScreenWatts.toStringAsFixed(1)} W',
                ),
                _FingerprintLine(
                  label: 'GPS',
                  value: '${(fp.gpsHighFreqMw / 1000).toStringAsFixed(1)} W',
                ),
                _FingerprintLine(
                  label: 'Camera / Video',
                  value: '${(fp.video1080pMw / 1000).toStringAsFixed(1)} W',
                ),
                _FingerprintLine(
                  label: '5G vs Wi-Fi',
                  value:
                      '+${((fp.network5gMw - fp.networkWifiMw) / 1000).toStringAsFixed(1)} W',
                ),
                _FingerprintLine(
                  label: 'Early Shutdown %',
                  value: '${fp.shutdownCutoffSoc.toStringAsFixed(0)}%',
                ),
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: () {
                    ctrl.runCalibrationBurst();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Twin calibrated with latest device trace'),
                      ),
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.mintSoft,
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Calibrate',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatThousands(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }
}

class _SegmentPill extends StatelessWidget {
  const _SegmentPill({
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
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _TelemetryTile extends StatelessWidget {
  const _TelemetryTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FingerprintLine extends StatelessWidget {
  const _FingerprintLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
