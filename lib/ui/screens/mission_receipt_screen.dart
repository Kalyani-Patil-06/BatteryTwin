import 'package:flutter/material.dart';

import '../../core/models/mission_receipt.dart';
import '../../main.dart';
import '../widgets/data_source_badge.dart';
import '../widgets/section_header.dart';

class MissionReceiptScreen extends StatelessWidget {
  const MissionReceiptScreen({super.key, required this.receipt});

  final MissionReceipt receipt;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Mission Receipt',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          ScreenSectionHeader(
            eyebrow: receipt.triggeredByShutdownGuard
                ? 'SHUTDOWN GUARD PROTECTED'
                : 'POST-RUN BREAKDOWN',
            title: receipt.title,
            subtitle:
                '${receipt.durationMinutes} min • Saved +${receipt.minutesGainedVsBaseline.toStringAsFixed(1)} min vs baseline',
          ),
          const SizedBox(height: 14),

          if (receipt.triggeredByShutdownGuard)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.mintSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.mintBorder),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, color: AppColors.primary),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Shutdown Guard ran: video segment finalized, sync preserved, receipt saved.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Predicted vs Modelled Actual per Component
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
                          'Component energy',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      DataSourceBadge(
                          source: DataSourceKind.simulatedCalibratedTwin),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Per-component actuals are modelled; total & residual use measured battery energy.',
                    style:
                        TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Text('Component',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary)),
                      ),
                      Expanded(
                        child: Text('Predicted',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary)),
                      ),
                      Expanded(
                        child: Text('Modelled',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary)),
                      ),
                    ],
                  ),
                  const Divider(height: 14, color: AppColors.cardBorder),
                  ...receipt.components.map(
                    (c) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(c.componentName,
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                          Expanded(
                            child: Text(
                              '${c.predictedMwh.round()} mWh',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '${c.modelledActualMwh.round()} mWh',
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 16, color: AppColors.cardBorder),
                  _SummaryRow(
                    label: 'Measured total (battery)',
                    value: '${receipt.measuredTotalMwh.round()} mWh',
                    bold: true,
                  ),
                  _SummaryRow(
                    label: 'Unexplained residual',
                    value:
                        '${receipt.residualMwh >= 0 ? '+' : ''}${receipt.residualMwh.round()} mWh',
                  ),
                  _SummaryRow(
                    label: 'Total forecast error',
                    value: '${receipt.totalErrorPercent.toStringAsFixed(1)}%',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Applied Levers
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Levers applied',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  if (receipt.appliedLevers.isEmpty)
                    const Text(
                      'No energy levers were applied during this run.',
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.textSecondary),
                    )
                  else
                    ...receipt.appliedLevers.map(
                      (l) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${l.tierCode} · ${l.title}',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            Text(
                              '+${l.minutesGained.toStringAsFixed(0)}m',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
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

          // Video Segments & Sync Stats
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Video segments & Sync queue',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 8),
                  _SummaryRow(
                    label: 'Sync completed / persisted',
                    value:
                        '${receipt.syncCompletedCount} / ${receipt.syncPersistedCount}',
                  ),
                  _SummaryRow(
                    label: 'Synthetic payload transferred',
                    value:
                        '${(receipt.syncTotalBytes / (1024 * 1024)).toStringAsFixed(2)} MB (avg delay ${receipt.syncAvgDelaySeconds.round()}s)',
                  ),
                  const Divider(height: 16, color: AppColors.cardBorder),
                  if (receipt.videoSegmentsSummary.isEmpty)
                    const Text(
                      'No video segments recorded during this run.',
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.textSecondary),
                    )
                  else
                    ...receipt.videoSegmentsSummary.map((seg) {
                      final preset = seg['preset_label'] ?? 'Video';
                      final dur = seg['duration_sec'] ?? 0;
                      final bytes = ((seg['file_size_bytes'] as num?)?.toInt() ?? 0) /
                          1024.0;
                      final ok = ((seg['finalized_cleanly'] as num?)?.toInt() ?? 0) == 1;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '$preset · ${dur}s (${bytes.toStringAsFixed(0)} KB)',
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              ok ? 'Finalized' : 'Incomplete',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ok ? AppColors.primary : AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
