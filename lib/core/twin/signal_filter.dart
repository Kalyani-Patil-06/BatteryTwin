import 'dart:math' as math;

/// Combines a short median window with a 1D Kalman filter to suppress
/// spiky Android fuel-gauge current readings, plus a SOC-delta fallback.
class PowerSignalFilter {
  PowerSignalFilter({
    this.medianWindowSize = 5,
    this.processNoise = 4500.0,
    this.measurementNoise = 25000.0,
  });

  final int medianWindowSize;
  final double processNoise;
  final double measurementNoise;

  final List<double> _recentRawMw = [];
  double _estimateMw = 1100.0;
  double _errorCov = 50000.0;
  bool _initialized = false;

  int? _lastSocLevel;
  DateTime? _lastSocTime;
  double _fallbackMw = 1100.0;

  double updateFromHardware({
    required double rawPowerMw,
    required bool isCharging,
    bool useKalman = true,
  }) {
    if (isCharging || rawPowerMw <= 10.0 || rawPowerMw > 18000.0) {
      return _estimateMw;
    }

    if (!useKalman) {
      _estimateMw = rawPowerMw;
      _initialized = true;
      return _estimateMw;
    }

    _recentRawMw.add(rawPowerMw);
    if (_recentRawMw.length > medianWindowSize) {
      _recentRawMw.removeAt(0);
    }

    final sorted = List<double>.from(_recentRawMw)..sort();
    final mid = sorted.length ~/ 2;
    final medianMw = sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid - 1] + sorted[mid]) / 2.0;

    if (!_initialized) {
      _estimateMw = medianMw;
      _initialized = true;
      return _estimateMw;
    }

    // Kalman predict + update
    final predictedCov = _errorCov + processNoise;
    final kalmanGain = predictedCov / (predictedCov + measurementNoise);
    _estimateMw = _estimateMw + kalmanGain * (medianMw - _estimateMw);
    _errorCov = (1.0 - kalmanGain) * predictedCov;
    return _estimateMw;
  }

  /// Graceful fallback when the device does not report BATTERY_PROPERTY_CURRENT_NOW.
  double updateFromSocDelta({
    required int batteryLevel,
    required DateTime timestamp,
    required double totalEnergyWh,
    required double priorEstimateMw,
  }) {
    if (_lastSocLevel == null || _lastSocTime == null) {
      _lastSocLevel = batteryLevel;
      _lastSocTime = timestamp;
      _fallbackMw = priorEstimateMw;
      return _fallbackMw;
    }

    final elapsedSec = timestamp.difference(_lastSocTime!).inSeconds;
    final deltaSoc = _lastSocLevel! - batteryLevel;

    if (deltaSoc > 0 && elapsedSec >= 15) {
      final elapsedHours = math.max(elapsedSec / 3600.0, 1e-4);
      final energyUsedWh = (deltaSoc / 100.0) * totalEnergyWh;
      final inferredMw = (energyUsedWh * 1000.0) / elapsedHours;
      _fallbackMw = (0.35 * inferredMw + 0.65 * _fallbackMw).clamp(120.0, 12000.0);
      _lastSocLevel = batteryLevel;
      _lastSocTime = timestamp;
    } else if (deltaSoc < 0) {
      // Device was charged
      _lastSocLevel = batteryLevel;
      _lastSocTime = timestamp;
    }

    return _fallbackMw;
  }

  double get currentEstimateMw => _initialized ? _estimateMw : _fallbackMw;
}
