import 'package:flutter/material.dart';

import '../../core/models/lever_action.dart';
import '../../main.dart';

class LeverWaterfallWidget extends StatelessWidget {
  const LeverWaterfallWidget({
    super.key,
    required this.selectedLevers,
  });

  final List<LeverAction> selectedLevers;

  @override
  Widget build(BuildContext context) {
    if (selectedLevers.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Mission already reaches ≥90% survival probability with no comfort adjustments needed.',
          style: TextStyle(color: AppColors.primary, fontSize: 13),
        ),
      );
    }

    final totalGain = selectedLevers
        .fold<double>(0.0, (sum, l) => sum + l.minutesGained)
        .clamp(1.0, 200.0);

    double cumulative = 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(selectedLevers.length, (i) {
        final lever = selectedLevers[i];
        final startRatio = (cumulative / totalGain).clamp(0.0, 0.85);
        cumulative += lever.minutesGained;
        final widthRatio = (lever.minutesGained / totalGain).clamp(0.12, 1.0 - startRatio);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${lever.tier.code}  ${lever.title}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '+${lever.minutesGained.toStringAsFixed(0)} min',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              LayoutBuilder(
                builder: (context, constraints) {
                  final totalW = constraints.maxWidth;
                  return Container(
                    height: 8,
                    width: totalW,
                    decoration: BoxDecoration(
                      color: AppColors.pillTrack,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          left: totalW * startRatio,
                          width: (totalW * widthRatio).clamp(16.0, totalW),
                          top: 0,
                          bottom: 0,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      }),
    );
  }
}
