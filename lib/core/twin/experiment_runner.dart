import 'dart:math' as math;

import '../models/telemetry_sample.dart';
import 'experiment_protocol.dart';

class ExperimentSamplePoint {
  const ExperimentSamplePoint({
    required this.timestamp,
    required this.soc,
    required this.voltageMv,
    required this.powerMw,
    required this.tempC,
    this.chargeCounterUah,
    this.energyCounterNwh,
  });

  final DateTime timestamp;
  final int soc;
  final int voltageMv;
  final double powerMw;
  final double tempC;
  final int? chargeCounterUah;
  final int? energyCounterNwh;

  Map<String, Object?> toDbMap(String runId) {
    return {
      'run_id': runId,
      'timestamp_ms': timestamp.millisecondsSinceEpoch,
      'soc': soc,
      'voltage_mv': voltageMv,
      'power_mw': powerMw,
      'temp_c': tempC,
      'charge_counter_uah': chargeCounterUah,
      'energy_counter_nwh': energyCounterNwh,
    };
  }
}

class ExperimentRunSummary {
  const ExperimentRunSummary({
    required this.id,
    required this.arm,
    required this.startedAt,
    required this.endedAt,
    required this.durationMinutes,
    required this.startSoc,
    required this.endSoc,
    required this.energyMwh,
    required this.usedCoulombCounter,
    required this.meanPowerMw,
    required this.meanTempC,
    required this.comfortScore,
    required this.predictedEndSoc,
    required this.networkType,
    required this.baselineBrightness,
    this.levelFallbackWarning = false,
  });

  final String id;
  final ExperimentArm arm;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationMinutes;
  final int startSoc;
  final int endSoc;
  final double energyMwh;
  final bool usedCoulombCounter;
  final double meanPowerMw;
  final double meanTempC;
  final double comfortScore;
  final double predictedEndSoc;
  final NetworkKind networkType;
  final double baselineBrightness;
  final bool levelFallbackWarning;

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'arm': arm.name,
      'started_at_ms': startedAt.millisecondsSinceEpoch,
      'ended_at_ms': endedAt.millisecondsSinceEpoch,
      'duration_minutes': durationMinutes,
      'start_soc': startSoc,
      'end_soc': endSoc,
      'energy_mwh': energyMwh,
      'used_coulomb_counter': usedCoulombCounter ? 1 : 0,
      'mean_power_mw': meanPowerMw,
      'mean_temp_c': meanTempC,
      'comfort_score': comfortScore,
      'predicted_end_soc': predictedEndSoc,
      'network_type': networkType.name,
      'baseline_brightness': baselineBrightness,
    };
  }

  factory ExperimentRunSummary.fromDbMap(Map<String, Object?> map) {
    final usedCounter = ((map['used_coulomb_counter'] as num?)?.toInt() ?? 0) == 1;
    return ExperimentRunSummary(
      id: map['id'] as String,
      arm: ExperimentArm.values.firstWhere(
        (a) => a.name == map['arm'],
        orElse: () => ExperimentArm.armAUnmanaged,
      ),
      startedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['started_at_ms'] as num).toInt(),
      ),
      endedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['ended_at_ms'] as num).toInt(),
      ),
      durationMinutes: (map['duration_minutes'] as num).toInt(),
      startSoc: (map['start_soc'] as num).toInt(),
      endSoc: (map['end_soc'] as num).toInt(),
      energyMwh: (map['energy_mwh'] as num).toDouble(),
      usedCoulombCounter: usedCounter,
      meanPowerMw: (map['mean_power_mw'] as num).toDouble(),
      meanTempC: (map['mean_temp_c'] as num).toDouble(),
      comfortScore: (map['comfort_score'] as num).toDouble(),
      predictedEndSoc: (map['predicted_end_soc'] as num).toDouble(),
      networkType: NetworkKind.fromString(map['network_type'] as String?),
      baselineBrightness: (map['baseline_brightness'] as num).toDouble(),
      levelFallbackWarning: !usedCounter,
    );
  }
}

class ExperimentArmStats {
  const ExperimentArmStats({
    required this.count,
    required this.meanEnergyMwh,
    required this.sdEnergyMwh,
    required this.meanComfortScore,
    required this.meanPowerMw,
  });

  final int count;
  final double meanEnergyMwh;
  final double sdEnergyMwh;
  final double meanComfortScore;
  final double meanPowerMw;
}

class ExperimentComparisonStats {
  const ExperimentComparisonStats({
    required this.armA,
    required this.armB,
    required this.percentEnergySaved,
    required this.isPreliminary,
    required this.suggestedNextArm,
  });

  final ExperimentArmStats armA;
  final ExperimentArmStats armB;
  final double percentEnergySaved;
  final bool isPreliminary;
  final ExperimentArm suggestedNextArm;
}

class ExperimentRunner {
  const ExperimentRunner._();

  /// Summarizes a completed run using primary CHARGE_COUNTER / ENERGY_COUNTER
  /// measurements, falling back to 1% level delta with an explicit coarse warning.
  static ExperimentRunSummary summarizeRun({
    required String runId,
    required ExperimentArm arm,
    required int durationMinutes,
    required List<ExperimentSamplePoint> samples,
    required List<ComfortSample> comfortSamples,
    required double predictedEndSoc,
    required NetworkKind networkType,
    required double baselineBrightness,
    double packEnergyWh = 17.325,
  }) {
    final first = samples.first;
    final last = samples.last;
    final meanVoltageMv = samples.map((s) => s.voltageMv).reduce((a, b) => a + b) /
        samples.length;
    final meanPowerMw = samples.map((s) => s.powerMw).reduce((a, b) => a + b) /
        samples.length;
    final meanTempC = samples.map((s) => s.tempC).reduce((a, b) => a + b) /
        samples.length;

    double energyMwh;
    var usedCounter = false;

    if (first.chargeCounterUah != null &&
        last.chargeCounterUah != null &&
        first.chargeCounterUah! > last.chargeCounterUah!) {
      final deltaUah = first.chargeCounterUah! - last.chargeCounterUah!;
      final deltaMah = deltaUah / 1000.0;
      energyMwh = deltaMah * (meanVoltageMv / 1000.0);
      usedCounter = true;
    } else if (first.energyCounterNwh != null &&
        last.energyCounterNwh != null &&
        first.energyCounterNwh! > last.energyCounterNwh!) {
      final deltaNwh = first.energyCounterNwh! - last.energyCounterNwh!;
      energyMwh = deltaNwh / 1e6;
      usedCounter = true;
    } else {
      final deltaSoc = math.max(0, first.soc - last.soc);
      energyMwh = (deltaSoc / 100.0) * (packEnergyWh * 1000.0);
      usedCounter = false;
    }

    return ExperimentRunSummary(
      id: runId,
      arm: arm,
      startedAt: first.timestamp,
      endedAt: last.timestamp,
      durationMinutes: durationMinutes,
      startSoc: first.soc,
      endSoc: last.soc,
      energyMwh: energyMwh,
      usedCoulombCounter: usedCounter,
      meanPowerMw: meanPowerMw,
      meanTempC: meanTempC,
      comfortScore: ExperimentProtocol.computeComfortScore(comfortSamples),
      predictedEndSoc: predictedEndSoc,
      networkType: networkType,
      baselineBrightness: baselineBrightness,
      levelFallbackWarning: !usedCounter,
    );
  }

  static ExperimentComparisonStats computeComparisonStats(
    List<ExperimentRunSummary> runs,
  ) {
    final aRuns =
        runs.where((r) => r.arm == ExperimentArm.armAUnmanaged).toList();
    final bRuns =
        runs.where((r) => r.arm == ExperimentArm.armBBatteryTwin).toList();

    final aStats = _armStats(aRuns);
    final bStats = _armStats(bRuns);

    final pctSaved = (aStats.count > 0 && bStats.count > 0 && aStats.meanEnergyMwh > 0)
        ? ((aStats.meanEnergyMwh - bStats.meanEnergyMwh) / aStats.meanEnergyMwh) *
            100.0
        : 0.0;

    // Alternating schedule A, B, A, B, A, B
    final nextArm = aRuns.length <= bRuns.length
        ? ExperimentArm.armAUnmanaged
        : ExperimentArm.armBBatteryTwin;

    return ExperimentComparisonStats(
      armA: aStats,
      armB: bStats,
      percentEnergySaved: pctSaved,
      isPreliminary: aStats.count < 3 || bStats.count < 3,
      suggestedNextArm: nextArm,
    );
  }

  static ExperimentArmStats _armStats(List<ExperimentRunSummary> runs) {
    if (runs.isEmpty) {
      return const ExperimentArmStats(
        count: 0,
        meanEnergyMwh: 0,
        sdEnergyMwh: 0,
        meanComfortScore: 1.0,
        meanPowerMw: 0,
      );
    }
    final n = runs.length;
    final meanE = runs.map((r) => r.energyMwh).reduce((a, b) => a + b) / n;
    final variance = n > 1
        ? runs
                .map((r) => math.pow(r.energyMwh - meanE, 2))
                .reduce((a, b) => a + b) /
            (n - 1)
        : 0.0;
    final meanC = runs.map((r) => r.comfortScore).reduce((a, b) => a + b) / n;
    final meanP = runs.map((r) => r.meanPowerMw).reduce((a, b) => a + b) / n;

    return ExperimentArmStats(
      count: n,
      meanEnergyMwh: meanE,
      sdEnergyMwh: math.sqrt(variance),
      meanComfortScore: meanC,
      meanPowerMw: meanP,
    );
  }
}
