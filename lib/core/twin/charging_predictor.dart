import 'dart:math' as math;

import '../models/telemetry_sample.dart';

class ChargingOpportunityDistribution {
  const ChargingOpportunityDistribution({
    required this.binCentersMinutes,
    required this.probabilities,
    required this.observedPlugIns,
    required this.peakClockLabel,
    required this.isSeededDemo,
  });

  final List<int> binCentersMinutes;
  final List<double> probabilities;
  final int observedPlugIns;
  final String peakClockLabel;
  final bool isSeededDemo;

  static const int coldStartThreshold = 5;
  bool get hasSufficientHistory => observedPlugIns >= coldStartThreshold;

  /// Samples a charger arrival minute from the normalized distribution.
  int sampleChargerMinute(math.Random rng) {
    if (probabilities.isEmpty || binCentersMinutes.isEmpty) return 120;
    final u = rng.nextDouble();
    var acc = 0.0;
    for (var i = 0; i < probabilities.length; i++) {
      acc += probabilities[i];
      if (u <= acc) return binCentersMinutes[i];
    }
    return binCentersMinutes.last;
  }
}

class ChargingPredictor {
  const ChargingPredictor._();

  static const List<int> _defaultBinsMin = [45, 75, 105, 135, 165, 210];

  /// Builds smoothed weekday vs. weekend histograms of hours until next plug-in
  /// from discharging -> charging transitions in telemetry history.
  static ChargingOpportunityDistribution buildDistribution({
    required List<TelemetrySample> samples,
    required DateTime referenceTime,
    bool isSeededDemo = false,
  }) {
    final isWeekend = referenceTime.weekday >= DateTime.saturday;
    final plugInTimes = <DateTime>[];

    for (var i = 1; i < samples.length; i++) {
      if (!samples[i - 1].isCharging && samples[i].isCharging) {
        plugInTimes.add(samples[i].timestamp);
      }
    }

    if (plugInTimes.length < ChargingOpportunityDistribution.coldStartThreshold) {
      return ChargingOpportunityDistribution(
        binCentersMinutes: _defaultBinsMin,
        probabilities: List<double>.filled(
          _defaultBinsMin.length,
          1.0 / _defaultBinsMin.length,
        ),
        observedPlugIns: plugInTimes.length,
        peakClockLabel: 'Not enough history yet',
        isSeededDemo: isSeededDemo,
      );
    }

    // Condition on weekday vs weekend and proximity to hour-of-day
    final counts = List<double>.filled(_defaultBinsMin.length, 0.35); // Laplace smoothing
    final hourHits = List<double>.filled(24, 0.0);

    for (final plug in plugInTimes) {
      final plugIsWeekend = plug.weekday >= DateTime.saturday;
      final weight = (plugIsWeekend == isWeekend) ? 1.5 : 0.6;
      hourHits[plug.hour] += weight;

      var minsUntil = plug.difference(referenceTime).inMinutes;
      if (minsUntil <= 0) {
        // Map time-of-day distance forward up to 4 hours
        final refTod = referenceTime.hour * 60 + referenceTime.minute;
        final plugTod = plug.hour * 60 + plug.minute;
        minsUntil = (plugTod - refTod);
        if (minsUntil <= 15) minsUntil += 180;
      }
      minsUntil = minsUntil.clamp(30, 240);

      var bestIdx = 0;
      var bestDist = 9999;
      for (var b = 0; b < _defaultBinsMin.length; b++) {
        final d = (_defaultBinsMin[b] - minsUntil).abs();
        if (d < bestDist) {
          bestDist = d;
          bestIdx = b;
        }
      }
      counts[bestIdx] += weight;
    }

    final total = counts.reduce((a, b) => a + b);
    final probs = counts.map((c) => c / total).toList();

    var peakHour = 19;
    var bestHourScore = -1.0;
    for (var h = 0; h < 24; h++) {
      if (hourHits[h] > bestHourScore) {
        bestHourScore = hourHits[h];
        peakHour = h;
      }
    }
    final peakLabel = _formatClock(peakHour, isSeededDemo ? 40 : 15);

    return ChargingOpportunityDistribution(
      binCentersMinutes: _defaultBinsMin,
      probabilities: probs,
      observedPlugIns: plugInTimes.length,
      peakClockLabel: peakLabel,
      isSeededDemo: isSeededDemo,
    );
  }

  /// Generates realistic weekday/weekend plug-in transitions for live demo use.
  static List<TelemetrySample> generateSeededDemoHistory() {
    final now = DateTime.now();
    final samples = <TelemetrySample>[];
    final plugHours = [19, 20, 19, 13, 19, 21, 19, 14];

    for (var d = 0; d < plugHours.length; d++) {
      final day = now.subtract(Duration(days: d));
      final plugTime = DateTime(day.year, day.month, day.day, plugHours[d], 40);
      samples.add(
        TelemetrySample(
          timestamp: plugTime.subtract(const Duration(minutes: 10)),
          batteryLevel: 26,
          voltageMv: 3780,
          temperatureC: 32.0,
          isCharging: false,
          isPowerSaveMode: false,
          screenBrightness: 0.7,
          isScreenOn: true,
          networkType: NetworkKind.wifi,
          isGpsActive: false,
          isCameraActive: false,
          cpuLoadEstimate: 0.3,
          filteredPowerMw: 1400,
          powerSource: PowerMeasurementSource.simulatedTrace,
        ),
      );
      samples.add(
        TelemetrySample(
          timestamp: plugTime,
          batteryLevel: 25,
          voltageMv: 4100,
          temperatureC: 33.0,
          isCharging: true,
          isPowerSaveMode: false,
          screenBrightness: 0.5,
          isScreenOn: false,
          networkType: NetworkKind.wifi,
          isGpsActive: false,
          isCameraActive: false,
          cpuLoadEstimate: 0.1,
          filteredPowerMw: 0,
          powerSource: PowerMeasurementSource.simulatedTrace,
        ),
      );
    }
    return samples;
  }

  static String _formatClock(int hour24, int minute) {
    final period = hour24 >= 12 ? 'pm' : 'am';
    final h12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$h12:${minute.toString().padLeft(2, '0')} $period';
  }
}
