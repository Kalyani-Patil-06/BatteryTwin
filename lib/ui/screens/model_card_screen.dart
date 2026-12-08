import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/greenhub_priors.dart';
import '../../core/state/twin_controller.dart';
import '../../main.dart';
import '../widgets/data_source_badge.dart';
import '../widgets/section_header.dart';

class ModelCardScreen extends ConsumerWidget {
  const ModelCardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fp = ref.watch(twinControllerProvider.select((s) => s.fingerprint));
    final entries = GreenHubPriors.buildProvenanceEntries(fp);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Model Card & Provenance',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          const ScreenSectionHeader(
            eyebrow: 'TRANSPARENCY & PROVENANCE',
            title: 'BatteryTwin Model',
            subtitle: 'Initial priors, calibrated on-device.',
          ),
          const SizedBox(height: 14),

          // Known Limitations Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Known limitations',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  '• Android-first: relies on BatteryManager and UsageStatsManager.\n'
                  '• Accuracy depends on your phone’s fuel-gauge hardware; devices without CURRENT_NOW fall back to 1% SOC deltas with wider uncertainty bands.\n'
                  '• The Nav + 5G + High Brightness interaction penalty is a hand-set initial prior until learned on-device.\n'
                  '• 90-minute projections are simulated from on-device calibrated coefficients, not 90-minute live runs.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.45,
                    color: Color(0xFF78350F),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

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
                        'Model coefficients & sources',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      DataSourceBadge(
                        source: fp.calibrationSamples > 0
                            ? DataSourceKind.measuredLive
                            : DataSourceKind.simulatedCalibratedTwin,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Samples observed on this device: ${fp.calibrationSamples}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...entries.map((e) => _PriorRow(entry: e)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorRow extends StatelessWidget {
  const _PriorRow({required this.entry});

  final PriorMetadataEntry entry;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (entry.provenance) {
      PriorProvenance.learnedOnDevice => (
          AppColors.mintSoft,
          AppColors.primary,
        ),
      PriorProvenance.literatureInformed => (
          const Color(0xFFEFF6FF),
          AppColors.chartBlue,
        ),
      PriorProvenance.handSetInitial => (
          AppColors.pillTrack,
          AppColors.textSecondary,
        ),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.name,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                entry.valueLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  entry.provenance.label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.notes,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
