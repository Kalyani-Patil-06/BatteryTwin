import 'package:flutter/material.dart';

import '../../main.dart';

enum DataSourceKind {
  measuredLive,
  simulatedCalibratedTwin,
  seededDemoData;

  String get label => switch (this) {
        DataSourceKind.measuredLive => 'Measured (live)',
        DataSourceKind.simulatedCalibratedTwin =>
          'Simulated (calibrated twin)',
        DataSourceKind.seededDemoData => 'Seeded demo data',
      };
}

class DataSourceBadge extends StatelessWidget {
  const DataSourceBadge({super.key, required this.source});

  final DataSourceKind source;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (source) {
      DataSourceKind.measuredLive => (
          AppColors.mintSoft,
          AppColors.primary,
          AppColors.mintBorder,
        ),
      DataSourceKind.simulatedCalibratedTwin => (
          const Color(0xFFEFF6FF),
          AppColors.chartBlue,
          const Color(0xFFBFDBFE),
        ),
      DataSourceKind.seededDemoData => (
          const Color(0xFFFFFBEB),
          const Color(0xFFB45309),
          const Color(0xFFFDE68A),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: border),
      ),
      child: Text(
        source.label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
