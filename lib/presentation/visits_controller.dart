import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/photo_store.dart';
import '../data/remote_sync_data_source.dart';
import '../data/sync_engine.dart';
import '../domain/sync_status.dart';
import '../domain/visit.dart';
import '../domain/visit_outcome.dart';
import '../domain/visit_repository.dart';

class VisitsController extends ChangeNotifier {
  VisitsController({
    required this.repository,
    required this.engine,
    required this.remote,
    required this.photos,
    this.firebaseProjectId,
    this.cloudConnected = true,
  });

  final VisitRepository repository;
  final SyncEngine engine;
  final FaultInjectingSyncDataSource remote;
  final PhotoStore photos;
  final String? firebaseProjectId;
  final bool cloudConnected;
  List<Visit> visits = [];
  bool loading = true;
  bool shouldOfferCloudRestore = false;
  bool restoringFromCloud = false;
  String? error;
  bool _disposed = false;
  int _refreshVersion = 0;
  StreamSubscription<void>? _subscription;
  Timer? _dayTimer;

  bool get offline => engine.offline;
  bool get simulateError => remote.simulateServerError;
  int get syncedCount =>
      visits.where((visit) => visit.syncStatus == SyncStatus.synced).length;

  Future<void> initialize() async {
    _subscription = engine.changes.listen((_) => unawaited(refresh()));
    try {
      await repository.recoverInterruptedSyncs();
      await refresh();
      if (cloudConnected && !offline) {
        final prompted = await repository.hasPromptedCloudRestore();
        final hasLocal = await repository.hasAnyVisits();
        if (!prompted && !hasLocal) {
          shouldOfferCloudRestore = true;
          _notify();
        } else if (!prompted && hasLocal) {
          await repository.markCloudRestorePrompted();
        }
      }
      _scheduleDayChange();
      unawaited(syncNow());
    } catch (e) {
      error = 'Could not open local visits: $e';
      loading = false;
      _notify();
    }
  }

  void _scheduleDayChange() {
    _dayTimer?.cancel();
    if (_disposed) return;
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _dayTimer = Timer(midnight.difference(now), () {
      unawaited(refresh());
      _scheduleDayChange();
    });
  }

  Future<void> refresh() async {
    final version = ++_refreshVersion;
    try {
      final result = await repository.forLocalDay(DateTime.now());
      if (_disposed || version != _refreshVersion) return;
      visits = result;
      error = null;
    } catch (e) {
      if (_disposed || version != _refreshVersion) return;
      error = 'Could not load visits: $e';
    }
    loading = false;
    _notify();
  }

  void setOffline(bool value) {
    engine.setOffline(value);
    _notify();
    if (!value) unawaited(syncNow());
  }

  void setSimulateError(bool value) {
    remote.simulateServerError = value;
    _notify();
  }

  Future<void> syncNow() async {
    try {
      await engine.syncAll();
      await refresh();
    } catch (e) {
      error = 'Sync could not finish: $e';
      _notify();
    }
  }

  Future<void> retry(String id) async {
    try {
      await engine.retry(id);
      await refresh();
    } catch (e) {
      error = 'Could not retry visit: $e';
      _notify();
    }
  }

  Future<void> dismissCloudRestorePrompt() async {
    shouldOfferCloudRestore = false;
    await repository.markCloudRestorePrompted();
    _notify();
  }

  /// Pulls previous visits uploaded from this device and saves them locally.
  /// Returns the number of restored visits, or null if the pull failed.
  Future<int?> pullFromCloud() async {
    shouldOfferCloudRestore = false;
    restoringFromCloud = true;
    _notify();
    try {
      await repository.markCloudRestorePrompted();
      final remoteVisits = await remote.fetchForCurrentDevice();
      for (final visit in remoteVisits) {
        await repository.saveIfAbsent(visit);
      }
      await refresh();
      return remoteVisits.length;
    } catch (e) {
      error = 'Could not restore cloud visits: $e';
      _notify();
      return null;
    } finally {
      restoringFromCloud = false;
      _notify();
    }
  }

  Future<void> save({
    required String shopName,
    required VisitOutcome outcome,
    String? note,
    String? photoPath,
  }) async {
    String? photoName;
    if (photoPath != null) photoName = await photos.persist(photoPath);
    try {
      await repository.save(
        Visit(
          id: const Uuid().v4(),
          shopName: shopName.trim(),
          outcome: outcome,
          note: note?.trim().isNotEmpty == true ? note!.trim() : null,
          photoName: photoName,
          createdAt: DateTime.now(),
        ),
      );
    } catch (_) {
      if (photoName != null) await photos.remove(photoName);
      rethrow;
    }
    await refresh();
    if (!offline) unawaited(syncNow());
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _dayTimer?.cancel();
    unawaited(_subscription?.cancel());
    engine.dispose();
    super.dispose();
  }
}
