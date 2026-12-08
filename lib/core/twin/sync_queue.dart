import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../models/telemetry_sample.dart';

/// Configurable HTTPS test endpoint (~1 MB synthetic zero-user-data payload).
const String defaultSyntheticSyncUrl =
    'https://speed.cloudflare.com/__down?bytes=1048576';

enum SyncJobStatus {
  queued,
  completed,
  persisted,
  failed,
}

class SyncJobRecord {
  const SyncJobRecord({
    required this.id,
    required this.missionId,
    required this.enqueueTime,
    required this.bytes,
    required this.networkType,
    required this.status,
    this.runTime,
    this.delaySeconds = 0,
  });

  final String id;
  final String missionId;
  final DateTime enqueueTime;
  final DateTime? runTime;
  final int bytes;
  final NetworkKind networkType;
  final int delaySeconds;
  final SyncJobStatus status;

  SyncJobRecord copyWith({
    DateTime? runTime,
    int? bytes,
    int? delaySeconds,
    SyncJobStatus? status,
  }) {
    return SyncJobRecord(
      id: id,
      missionId: missionId,
      enqueueTime: enqueueTime,
      runTime: runTime ?? this.runTime,
      bytes: bytes ?? this.bytes,
      networkType: networkType,
      delaySeconds: delaySeconds ?? this.delaySeconds,
      status: status ?? this.status,
    );
  }

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'mission_id': missionId,
      'enqueue_time_ms': enqueueTime.millisecondsSinceEpoch,
      'run_time_ms': runTime?.millisecondsSinceEpoch,
      'bytes': bytes,
      'network_type': networkType.name,
      'delay_sec': delaySeconds,
      'status': status.name,
    };
  }
}

typedef PayloadFetcher = Future<int> Function(String url);

class DeferredSyncQueue {
  DeferredSyncQueue({
    this.interval = const Duration(seconds: 60),
    this.safetyCap = const Duration(minutes: 15),
    this.testPayloadUrl = defaultSyntheticSyncUrl,
    this.useLoopback = false,
    PayloadFetcher? fetcher,
    this.onJobUpdated,
    DateTime Function()? clock,
  })  : _customFetcher = fetcher,
        _clock = clock ?? DateTime.now;

  final Duration interval;
  final Duration safetyCap;
  final String testPayloadUrl;
  bool useLoopback;
  final PayloadFetcher? _customFetcher;
  final Future<void> Function(SyncJobRecord job)? onJobUpdated;
  final DateTime Function() _clock;

  final List<SyncJobRecord> _pending = [];
  final List<SyncJobRecord> _history = [];

  Timer? _producerTimer;
  HttpServer? _loopbackServer;
  String _missionId = 'mission';
  bool _syncPaused = false;
  bool _isTransferring = false;
  bool _wasQueuedOnCellular = false;
  int _seq = 0;

  int get queueDepth => _pending.length;
  bool get syncPaused => _syncPaused;
  bool get isTransferring => _isTransferring;
  List<SyncJobRecord> get pendingJobs => List.unmodifiable(_pending);
  List<SyncJobRecord> get allJobs => List.unmodifiable(_history);

  int get totalBytesTransferred => _history
      .where((j) => j.status == SyncJobStatus.completed)
      .fold<int>(0, (sum, j) => sum + j.bytes);

  int get completedCount =>
      _history.where((j) => j.status == SyncJobStatus.completed).length;

  int get persistedCount =>
      _history.where((j) => j.status == SyncJobStatus.persisted).length;

  Duration get oldestJobAge {
    if (_pending.isEmpty) return Duration.zero;
    return _clock().difference(_pending.first.enqueueTime);
  }

  void setSyncPaused(bool paused) {
    _syncPaused = paused;
  }

  void start({
    required String missionId,
    required NetworkKind Function() networkProvider,
    required bool Function() isChargingProvider,
  }) {
    _missionId = missionId;
    _pending.clear();
    _history.clear();
    _wasQueuedOnCellular = false;
    _seq = 0;

    _producerTimer?.cancel();
    _producerTimer = Timer.periodic(interval, (_) {
      enqueueAndEvaluate(
        networkType: networkProvider(),
        isCharging: isChargingProvider(),
      );
    });
  }

  Future<void> enqueueAndEvaluate({
    required NetworkKind networkType,
    required bool isCharging,
    bool missionEnded = false,
  }) async {
    if (!missionEnded) {
      _seq++;
      final now = _clock();
      final job = SyncJobRecord(
        id: '${_missionId}_sync_$_seq',
        missionId: _missionId,
        enqueueTime: now,
        bytes: 1048576,
        networkType: networkType,
        status: SyncJobStatus.queued,
      );
      _pending.add(job);
      _history.add(job);
      if (networkType == NetworkKind.cellular4g ||
          networkType == NetworkKind.cellular5g) {
        _wasQueuedOnCellular = true;
      }
      await onJobUpdated?.call(job);
    }

    if (shouldFlush(
      networkType: networkType,
      isCharging: isCharging,
      missionEnded: missionEnded,
    )) {
      await flushPending(networkType: networkType);
    }
  }

  /// Re-evaluates existing pending jobs (e.g., after charger plug-in or Wi-Fi recovery).
  Future<void> evaluatePending({
    required NetworkKind networkType,
    required bool isCharging,
  }) async {
    if (shouldFlush(
      networkType: networkType,
      isCharging: isCharging,
    )) {
      await flushPending(networkType: networkType);
    }
  }

  Future<void> stopProducerOnly() async {
    _producerTimer?.cancel();
    _producerTimer = null;
    await _loopbackServer?.close(force: true);
    _loopbackServer = null;
  }

  bool shouldFlush({
    required NetworkKind networkType,
    required bool isCharging,
    bool missionEnded = false,
  }) {
    if (_pending.isEmpty) return false;
    if (!_syncPaused) return true;
    if (missionEnded) return true;
    if (isCharging) return true;
    if (_wasQueuedOnCellular && networkType == NetworkKind.wifi) return true;
    if (oldestJobAge >= safetyCap) return true;
    return false;
  }

  Future<int> flushPending({required NetworkKind networkType}) async {
    if (_pending.isEmpty) return 0;
    if (networkType == NetworkKind.offline && !useLoopback) return 0;

    _isTransferring = true;
    var flushed = 0;
    final toRun = List<SyncJobRecord>.from(_pending);
    _pending.clear();

    try {
      final url = useLoopback ? await _ensureLoopbackUrl() : testPayloadUrl;
      for (final job in toRun) {
        final started = _clock();
        final delaySec = started.difference(job.enqueueTime).inSeconds.clamp(0, 86400);
        try {
          final bytes = await _fetchBytes(url);
          final done = job.copyWith(
            runTime: started,
            bytes: bytes,
            delaySeconds: delaySec,
            status: SyncJobStatus.completed,
          );
          _replaceHistory(done);
          await onJobUpdated?.call(done);
          flushed++;
        } catch (_) {
          final failed = job.copyWith(
            runTime: started,
            delaySeconds: delaySec,
            status: SyncJobStatus.failed,
          );
          _replaceHistory(failed);
          await onJobUpdated?.call(failed);
        }
      }
      _wasQueuedOnCellular = false;
    } finally {
      _isTransferring = false;
    }
    return flushed;
  }

  /// Persists queued jobs without doing network I/O (used by Shutdown Guard when offline/cellular).
  Future<void> persistPendingWithoutNetwork() async {
    if (_pending.isEmpty) return;
    final toPersist = List<SyncJobRecord>.from(_pending);
    _pending.clear();
    for (final job in toPersist) {
      final saved = job.copyWith(
        status: SyncJobStatus.persisted,
        delaySeconds: _clock().difference(job.enqueueTime).inSeconds.clamp(0, 86400),
      );
      _replaceHistory(saved);
      await onJobUpdated?.call(saved);
    }
  }

  Future<void> stop({
    required NetworkKind networkType,
    required bool isCharging,
    bool allowFlush = true,
  }) async {
    _producerTimer?.cancel();
    _producerTimer = null;
    if (allowFlush) {
      await enqueueAndEvaluate(
        networkType: networkType,
        isCharging: isCharging,
        missionEnded: true,
      );
    } else {
      await persistPendingWithoutNetwork();
    }
    await _loopbackServer?.close(force: true);
    _loopbackServer = null;
  }

  void _replaceHistory(SyncJobRecord updated) {
    final idx = _history.indexWhere((j) => j.id == updated.id);
    if (idx >= 0) {
      _history[idx] = updated;
    } else {
      _history.add(updated);
    }
  }

  Future<int> _fetchBytes(String url) async {
    if (_customFetcher != null) return _customFetcher(url);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.getUrl(Uri.parse(url));
      final resp = await req.close();
      var total = 0;
      await for (final chunk in resp) {
        total += chunk.length;
      }
      return total > 0 ? total : 1048576;
    } finally {
      client.close();
    }
  }

  Future<String> _ensureLoopbackUrl() async {
    if (_loopbackServer == null) {
      final payload = Uint8List(1024 * 1024);
      _loopbackServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _loopbackServer!.listen((request) async {
        request.response
          ..statusCode = HttpStatus.ok
          ..headers.contentLength = payload.length
          ..add(payload);
        await request.response.close();
      });
    }
    return 'http://127.0.0.1:${_loopbackServer!.port}/payload';
  }
}
