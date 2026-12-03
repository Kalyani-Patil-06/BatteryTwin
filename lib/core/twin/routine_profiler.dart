import '../models/mission_contract.dart';
import '../models/telemetry_sample.dart';

class AppUsageCategoryStat {
  const AppUsageCategoryStat({
    required this.category,
    required this.minutesToday,
    required this.estimatedSharePct,
  });

  final String category;
  final int minutesToday;
  final double estimatedSharePct;
}

class RoutineProfile {
  const RoutineProfile({
    required this.dominantProfile,
    required this.typicalBrightness,
    required this.typicalNetwork,
    required this.usageStatsGranted,
    required this.categoryBreakdown,
    required this.hourlyDrainPct,
  });

  final String dominantProfile;
  final double typicalBrightness;
  final NetworkKind typicalNetwork;
  final bool usageStatsGranted;
  final List<AppUsageCategoryStat> categoryBreakdown;
  final List<double> hourlyDrainPct;

  factory RoutineProfile.initialFallback() {
    return const RoutineProfile(
      dominantProfile: 'Mixed Mobility & Media',
      typicalBrightness: 0.72,
      typicalNetwork: NetworkKind.cellular4g,
      usageStatsGranted: false,
      categoryBreakdown: [
        AppUsageCategoryStat(
          category: 'Maps & Navigation',
          minutesToday: 42,
          estimatedSharePct: 31,
        ),
        AppUsageCategoryStat(
          category: 'Camera & Media',
          minutesToday: 28,
          estimatedSharePct: 26,
        ),
        AppUsageCategoryStat(
          category: 'Video & Streaming',
          minutesToday: 54,
          estimatedSharePct: 25,
        ),
        AppUsageCategoryStat(
          category: 'Messaging & Sync',
          minutesToday: 65,
          estimatedSharePct: 18,
        ),
      ],
      hourlyDrainPct: [1.8, 2.2, 4.9, 7.6, 5.4, 3.1, 6.8, 8.2],
    );
  }
}

class RoutineProfiler {
  const RoutineProfiler._();

  static RoutineProfile buildProfile({
    required List<TelemetrySample> samples,
    required List<Map<String, dynamic>> rawAppUsage,
    required bool usageStatsGranted,
  }) {
    if (samples.isEmpty && rawAppUsage.isEmpty) {
      return RoutineProfile.initialFallback();
    }

    double avgBright = 0.72;
    NetworkKind dominantNet = NetworkKind.wifi;

    if (samples.isNotEmpty) {
      final screenSamples = samples.where((s) => s.isScreenOn).toList();
      if (screenSamples.isNotEmpty) {
        avgBright = screenSamples
                .map((s) => s.screenBrightness)
                .reduce((a, b) => a + b) /
            screenSamples.length;
      }

      final counts = <NetworkKind, int>{};
      for (final s in samples) {
        counts[s.networkType] = (counts[s.networkType] ?? 0) + 1;
      }
      dominantNet = counts.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
    }

    final categories = <AppUsageCategoryStat>[];
    String dominantLabel = 'Mixed Mobility & Media';

    if (rawAppUsage.isNotEmpty) {
      final bucketMinutes = <String, int>{
        'Maps & Navigation': 0,
        'Camera & Media': 0,
        'Video & Social': 0,
        'Messaging & Other': 0,
      };

      for (final entry in rawAppUsage) {
        final pkg = (entry['packageName'] as String? ?? '').toLowerCase();
        final mins = ((entry['totalMinutes'] as num?)?.toDouble() ?? 0).round();
        if (mins <= 0) continue;

        if (pkg.contains('map') ||
            pkg.contains('nav') ||
            pkg.contains('uber') ||
            pkg.contains('ola')) {
          bucketMinutes['Maps & Navigation'] =
              bucketMinutes['Maps & Navigation']! + mins;
        } else if (pkg.contains('cam') ||
            pkg.contains('photo') ||
            pkg.contains('gallery')) {
          bucketMinutes['Camera & Media'] =
              bucketMinutes['Camera & Media']! + mins;
        } else if (pkg.contains('youtube') ||
            pkg.contains('video') ||
            pkg.contains('netflix') ||
            pkg.contains('instagram') ||
            pkg.contains('chrome')) {
          bucketMinutes['Video & Social'] =
              bucketMinutes['Video & Social']! + mins;
        } else {
          bucketMinutes['Messaging & Other'] =
              bucketMinutes['Messaging & Other']! + mins;
        }
      }

      final totalMins = bucketMinutes.values.fold<int>(0, (a, b) => a + b);
      if (totalMins > 0) {
        for (final kv in bucketMinutes.entries) {
          categories.add(
            AppUsageCategoryStat(
              category: kv.key,
              minutesToday: kv.value,
              estimatedSharePct: (kv.value / totalMins) * 100.0,
            ),
          );
        }
        categories.sort((a, b) => b.minutesToday.compareTo(a.minutesToday));
        dominantLabel = categories.first.category;
      }
    }

    final fallback = RoutineProfile.initialFallback();
    final hourly = _computeHourlyDrain(samples);

    return RoutineProfile(
      dominantProfile: dominantLabel,
      typicalBrightness: avgBright.clamp(0.25, 1.0),
      typicalNetwork: dominantNet,
      usageStatsGranted: usageStatsGranted,
      categoryBreakdown:
          categories.isNotEmpty ? categories : fallback.categoryBreakdown,
      hourlyDrainPct: hourly ?? fallback.hourlyDrainPct,
    );
  }

  static List<double>? _computeHourlyDrain(List<TelemetrySample> samples) {
    if (samples.length < 8) return null;
    final chunkSize = (samples.length / 8).floor().clamp(1, samples.length);
    final bars = <double>[];
    for (var i = 0; i < 8; i++) {
      final start = i * chunkSize;
      final end = (i == 7) ? samples.length : (start + chunkSize);
      if (start >= samples.length) break;
      final slice = samples.sublist(start, end);
      final avgMw = slice.map((s) => s.filteredPowerMw).reduce((a, b) => a + b) /
          slice.length;
      // Convert average mW into %/hr assuming ~17.3 Wh battery
      bars.add(((avgMw / 17325.0) * 100.0).clamp(0.5, 35.0));
    }
    return bars.length >= 4 ? bars : null;
  }

  /// Pre-fills Mission Contract segment brightness from the learned user routine.
  static MissionContract personalizeMission(
    MissionContract base,
    RoutineProfile profile,
  ) {
    return base.copyWith(
      segments: base.segments
          .map(
            (s) => s.copyWith(
              targetBrightness: s.activity.screenUsuallyOn
                  ? ((s.targetBrightness + profile.typicalBrightness) / 2.0)
                      .clamp(0.35, 0.95)
                  : s.targetBrightness,
            ),
          )
          .toList(),
    );
  }
}
