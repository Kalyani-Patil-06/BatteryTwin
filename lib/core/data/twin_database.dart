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
      version: 2,
      onCreate: (db, version) async {
        await _createV1Tables(db);
        await _createV2Tables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(db);
        }
      },
    );
    return _db!;
  }

  Future<void> _createV1Tables(Database db) async {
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
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS video_segments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        mission_id TEXT NOT NULL,
        start_time_ms INTEGER NOT NULL,
        duration_sec INTEGER NOT NULL,
        preset_label TEXT NOT NULL,
        fps INTEGER NOT NULL,
        video_bitrate INTEGER NOT NULL,
        file_path TEXT NOT NULL,
        file_size_bytes INTEGER NOT NULL,
        finalized_cleanly INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_jobs (
        id TEXT PRIMARY KEY,
        mission_id TEXT NOT NULL,
        enqueue_time_ms INTEGER NOT NULL,
        run_time_ms INTEGER,
        bytes INTEGER NOT NULL,
        network_type TEXT NOT NULL,
        delay_sec INTEGER NOT NULL,
        status TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS experiment_runs (
        id TEXT PRIMARY KEY,
        arm TEXT NOT NULL,
        started_at_ms INTEGER NOT NULL,
        ended_at_ms INTEGER NOT NULL,
        duration_minutes INTEGER NOT NULL,
        start_soc INTEGER NOT NULL,
        end_soc INTEGER NOT NULL,
        energy_mwh REAL NOT NULL,
        used_coulomb_counter INTEGER NOT NULL,
        mean_power_mw REAL NOT NULL,
        mean_temp_c REAL NOT NULL,
        comfort_score REAL NOT NULL,
        predicted_end_soc REAL NOT NULL,
        network_type TEXT NOT NULL,
        baseline_brightness REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS experiment_samples (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        run_id TEXT NOT NULL,
        timestamp_ms INTEGER NOT NULL,
        soc INTEGER NOT NULL,
        voltage_mv INTEGER NOT NULL,
        power_mw REAL NOT NULL,
        temp_c REAL NOT NULL,
        charge_counter_uah INTEGER,
        energy_counter_nwh INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS mission_receipts (
        id TEXT PRIMARY KEY,
        created_at_ms INTEGER NOT NULL,
        title TEXT NOT NULL,
        payload_json TEXT NOT NULL
      )
    ''');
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

  Future<void> insertVideoSegment(Map<String, Object?> row) async {
    final db = await database;
    await db.insert('video_segments', row);
  }

  Future<List<Map<String, Object?>>> getVideoSegments({String? missionId}) async {
    final db = await database;
    return db.query(
      'video_segments',
      where: missionId != null ? 'mission_id = ?' : null,
      whereArgs: missionId != null ? [missionId] : null,
      orderBy: 'start_time_ms DESC',
    );
  }

  Future<void> upsertSyncJob(Map<String, Object?> row) async {
    final db = await database;
    await db.insert(
      'sync_jobs',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertExperimentRun(Map<String, Object?> row) async {
    final db = await database;
    await db.insert(
      'experiment_runs',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertExperimentSample(Map<String, Object?> row) async {
    final db = await database;
    await db.insert('experiment_samples', row);
  }

  Future<List<Map<String, Object?>>> getExperimentRuns() async {
    final db = await database;
    return db.query('experiment_runs', orderBy: 'started_at_ms DESC');
  }

  Future<void> insertMissionReceipt(Map<String, Object?> row) async {
    final db = await database;
    await db.insert(
      'mission_receipts',
      row,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, Object?>>> getMissionReceipts({int limit = 20}) async {
    final db = await database;
    return db.query(
      'mission_receipts',
      orderBy: 'created_at_ms DESC',
      limit: limit,
    );
  }

  Future<void> clearAll() async {
    final db = await database;
    await db.delete('telemetry_samples');
    await db.delete('calibration_log');
    await db.delete('kv_store');
    await db.delete('video_segments');
    await db.delete('sync_jobs');
    await db.delete('experiment_runs');
    await db.delete('experiment_samples');
    await db.delete('mission_receipts');
  }
}
