import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/power_fingerprint.dart';
import '../models/telemetry_sample.dart';

class CalibrationHistoryEntry {
  const CalibrationHistoryEntry({
    required this.timestamp,
    required this.predictedPowerMw,
    required this.observedPowerMw,
    required this.maePct,
  });

  final DateTime timestamp;
  final double predictedPowerMw;
  final double observedPowerMw;
  final double maePct;
}

class TwinDatabase {
  TwinDatabase._();
  static final TwinDatabase instance = TwinDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'batterytwin.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE telemetry_samples (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp_ms INTEGER NOT NULL,
            battery_level INTEGER NOT NULL,
            voltage_mv INTEGER NOT NULL,
            current_ma REAL,
            avg_current_ma REAL,
            charge_counter_uah INTEGER,
            energy_counter_nwh INTEGER,
            temperature_c REAL NOT NULL,
            is_charging INTEGER NOT NULL,
            is_power_save INTEGER NOT NULL,
            screen_brightness REAL NOT NULL,
            is_screen_on INTEGER NOT NULL,
            network_type TEXT NOT NULL,
            is_gps_active INTEGER NOT NULL,
            is_camera_active INTEGER NOT NULL,
            cpu_load REAL NOT NULL,
            filtered_power_mw REAL NOT NULL,
            power_source TEXT NOT NULL,
            sampler_overhead REAL NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE kv_store (
            k TEXT PRIMARY KEY,
            v TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE calibration_log (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            timestamp_ms INTEGER NOT NULL,
            predicted_mw REAL NOT NULL,
            observed_mw REAL NOT NULL,
            mae_pct REAL NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> insertSample(TelemetrySample sample) async {
    final db = await database;
    await db.insert('telemetry_samples', sample.toMap());
  }

  Future<List<TelemetrySample>> getRecentSamples({int limit = 180}) async {
    final db = await database;
    final rows = await db.query(
      'telemetry_samples',
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows.map(TelemetrySample.fromMap).toList().reversed.toList();
  }

  Future<void> saveFingerprint(PowerFingerprint fp) async {
    final db = await database;
    await db.insert(
      'kv_store',
      {'k': 'fingerprint', 'v': jsonEncode(fp.toMap())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<PowerFingerprint?> loadFingerprint() async {
    final db = await database;
    final rows = await db.query(
      'kv_store',
      where: 'k = ?',
      whereArgs: ['fingerprint'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = jsonDecode(rows.first['v'] as String) as Map<String, dynamic>;
    return PowerFingerprint.fromMap(raw);
  }

  Future<void> logCalibrationPoint({
    required DateTime timestamp,
    required double predictedPowerMw,
    required double observedPowerMw,
    required double maePct,
  }) async {
    final db = await database;
    await db.insert('calibration_log', {
      'timestamp_ms': timestamp.millisecondsSinceEpoch,
      'predicted_mw': predictedPowerMw,
      'observed_mw': observedPowerMw,
      'mae_pct': maePct,
    });
  }

  Future<List<CalibrationHistoryEntry>> getCalibrationHistory({
    int limit = 60,
  }) async {
    final db = await database;
    final rows = await db.query(
      'calibration_log',
      orderBy: 'timestamp_ms DESC',
      limit: limit,
    );
    return rows
        .map(
          (r) => CalibrationHistoryEntry(
            timestamp: DateTime.fromMillisecondsSinceEpoch(
              (r['timestamp_ms'] as num).toInt(),
            ),
            predictedPowerMw: (r['predicted_mw'] as num).toDouble(),
            observedPowerMw: (r['observed_mw'] as num).toDouble(),
            maePct: (r['mae_pct'] as num).toDouble(),
          ),
        )
        .toList()
        .reversed
        .toList();
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('telemetry_samples');
    await db.delete('calibration_log');
    await db.delete('kv_store');
  }
}
