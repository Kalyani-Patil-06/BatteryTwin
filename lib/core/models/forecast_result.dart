class TimeSeriesPoint {
  const TimeSeriesPoint({
    required this.minute,
    required this.p10,
    required this.p50,
    required this.p90,
  });

  final int minute;
  final double p10;
  final double p50;
  final double p90;
}

class ForecastResult {
  const ForecastResult({
    required this.timeline,
    required this.successProbability,
    required this.medianEndSoc,
    required this.p10EndSoc,
    required this.p90EndSoc,
    required this.medianTimeToCutoffMinutes,
    required this.expectedTotalEnergyWh,
    required this.shutdownEventsCount,
    required this.totalRollouts,
    required this.usedHardwareCurrent,
    required this.policyLabel,
    this.comfortScore = 100.0,
  });

  final List<TimeSeriesPoint> timeline;
  final double successProbability;
  final double medianEndSoc;
  final double p10EndSoc;
  final double p90EndSoc;
  final double medianTimeToCutoffMinutes;
  final double expectedTotalEnergyWh;
  final int shutdownEventsCount;
  final int totalRollouts;
  final bool usedHardwareCurrent;
  final String policyLabel;
  final double comfortScore;

  int get successPercent => (successProbability * 100).round().clamp(0, 100);
}
