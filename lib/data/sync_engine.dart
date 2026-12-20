import 'dart:async';

import '../domain/sync_status.dart';
import '../domain/visit_repository.dart';
import 'remote_sync_data_source.dart';

/// Coordinates foreground sync. The database is the source of truth.
class SyncEngine {
  SyncEngine({
    required this.repository,
    required this.remote,
    this.backoff = const [Duration(seconds: 1), Duration(seconds: 2)],
  });

  final VisitRepository repository;
  final RemoteSyncDataSource remote;
  final List<Duration> backoff;
  static const maxAttempts = 3;

  final _changes = StreamController<void>.broadcast(sync: true);
  final Map<String, Future<void>> _inFlight = {};
  final Map<String, Timer> _timers = {};
  bool _offline = false;
  bool _disposed = false;

  Stream<void> get changes => _changes.stream;
  bool get offline => _offline;

  void setOffline(bool value) {
    _offline = value;
    if (value) {
      for (final timer in _timers.values) {
        timer.cancel();
      }
      _timers.clear();
    }
  }

  void _notify() {
    if (!_disposed) _changes.add(null);
  }

  // Claim synchronously, before any database or network await.
  Future<void> _exclusive(String id, Future<void> Function() action) {
    if (_disposed) return Future.value();
    final active = _inFlight[id];
    if (active != null) return active;
    final future = Future<void>.microtask(action).whenComplete(() {
      _inFlight.remove(id);
    });
    _inFlight[id] = future;
    return future;
  }

  Future<void> syncAll() async {
    if (_offline || _disposed) return;
    final queue = await repository.syncQueue();
    // The repository returns oldest visits first.
    for (final visit in queue) {
      if (_offline || _disposed) break;
      if (_timers.containsKey(visit.id)) continue;
      await _exclusive(visit.id, () => _attempt(visit.id));
    }
  }

  Future<void> _attempt(String id) async {
    if (_offline || _disposed) return;
    final visit = await repository.find(id);
    if (visit == null ||
        (visit.syncStatus != SyncStatus.pending &&
            visit.syncStatus != SyncStatus.failed) ||
        visit.retryCount >= maxAttempts ||
        _offline ||
        _disposed) {
      return;
    }
    await repository.updateSync(id, SyncStatus.syncing, visit.retryCount);
    _notify();
    // Mode may change while the database write is in progress.
    if (_offline || _disposed) {
      await repository.updateSync(id, SyncStatus.pending, visit.retryCount);
      _notify();
      return;
    }
    try {
      await remote.send(visit);
    } catch (_) {
      final attempts = visit.retryCount + 1;
      await repository.updateSync(id, SyncStatus.failed, attempts);
      _notify();
      if (!_offline && !_disposed && attempts < maxAttempts) {
        final delay = backoff[attempts - 1];
        _timers[id]?.cancel();
        _timers[id] = Timer(delay, () {
          _timers.remove(id);
          if (_offline || _disposed) return;
          unawaited(_exclusive(id, () => _attempt(id)));
        });
      }
      return;
    }
    await repository.updateSync(id, SyncStatus.synced, visit.retryCount);
    _notify();
  }

  /// A manual retry starts a fresh attempt budget, even while offline.
  Future<void> retry(String id) async {
    final active = _inFlight[id];
    if (active != null) await active;
    await _exclusive(id, () async {
      _timers.remove(id)?.cancel();
      final visit = await repository.find(id);
      if (visit == null || visit.syncStatus != SyncStatus.failed) return;
      await repository.updateSync(id, SyncStatus.pending, 0);
      _notify();
      if (!_offline && !_disposed) await _attempt(id);
    });
  }

  void dispose() {
    _disposed = true;
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    unawaited(_changes.close());
  }
}
