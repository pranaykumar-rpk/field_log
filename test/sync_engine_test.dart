import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:field_log/data/device_info_provider.dart';
import 'package:field_log/data/fake_sync_data_source.dart';
import 'package:field_log/data/firestore_sync_data_source.dart';
import 'package:field_log/data/photo_store.dart';
import 'package:field_log/data/remote_sync_data_source.dart';
import 'package:field_log/data/sync_engine.dart';
import 'package:field_log/domain/sync_status.dart';
import 'package:field_log/domain/visit.dart';
import 'package:field_log/domain/visit_outcome.dart';
import 'package:field_log/domain/visit_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryVisitRepository implements VisitRepository {
  final Map<String, Visit> _visits = {};
  bool _prompted = false;

  @override
  Future<void> save(Visit visit) async {
    _visits[visit.id] = visit;
  }

  @override
  Future<void> saveIfAbsent(Visit visit) async {
    _visits.putIfAbsent(visit.id, () => visit);
  }

  @override
  Future<bool> hasAnyVisits() async => _visits.isNotEmpty;

  @override
  Future<bool> hasPromptedCloudRestore() async => _prompted;

  @override
  Future<void> markCloudRestorePrompted() async => _prompted = true;

  @override
  Future<List<Visit>> forLocalDay(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final list = _visits.values
        .where((v) => !v.createdAt.isBefore(start) && v.createdAt.isBefore(end))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<List<Visit>> syncQueue() async {
    final list = _visits.values
        .where(
          (v) =>
              v.syncStatus == SyncStatus.pending ||
              v.syncStatus == SyncStatus.failed,
        )
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Future<Visit?> find(String id) async => _visits[id];

  @override
  Future<void> updateSync(String id, SyncStatus status, int retryCount) async {
    final existing = _visits[id];
    if (existing != null) {
      _visits[id] = existing.withSync(status: status, retryCount: retryCount);
    }
  }

  @override
  Future<void> recoverInterruptedSyncs() async {
    for (final entry in _visits.entries.toList()) {
      if (entry.value.syncStatus == SyncStatus.syncing) {
        _visits[entry.key] = entry.value.withSync(
          status: SyncStatus.pending,
          retryCount: entry.value.retryCount,
        );
      }
    }
  }
}

class _FlakyRemote implements RemoteSyncDataSource {
  _FlakyRemote({required this.failuresBeforeSuccess});

  final int failuresBeforeSuccess;
  int attempts = 0;

  @override
  Future<void> send(Visit visit) async {
    attempts++;
    if (attempts <= failuresBeforeSuccess) {
      throw StateError('Transient error #$attempts');
    }
  }

  @override
  Future<List<Visit>> fetchForCurrentDevice() async => const [];
}

Visit _sampleVisit(String id) => Visit(
  id: id,
  shopName: 'Corner Mart',
  outcome: VisitOutcome.orderPlaced,
  note: 'Restocked beverages',
  createdAt: DateTime(2026, 6, 15, 10, 0),
);

void main() {
  group('SyncEngine', () {
    test('syncs pending visits and marks them synced', () async {
      final repo = _InMemoryVisitRepository();
      final remote = FakeSyncDataSource(latency: Duration.zero);
      final engine = SyncEngine(
        repository: repo,
        remote: remote,
        backoff: const [Duration(milliseconds: 5), Duration(milliseconds: 10)],
      );
      addTearDown(engine.dispose);

      await repo.save(_sampleVisit('v1'));
      await engine.syncAll();

      final saved = await repo.find('v1');
      expect(saved?.syncStatus, SyncStatus.synced);
      expect(remote.syncedIds, contains('v1'));
      expect(remote.sendAttempts['v1'], 1);
    });

    test('retries with backoff on transient failure and then succeeds', () async {
      final repo = _InMemoryVisitRepository();
      final remote = _FlakyRemote(failuresBeforeSuccess: 2);
      final engine = SyncEngine(
        repository: repo,
        remote: remote,
        backoff: const [
          Duration(milliseconds: 10),
          Duration(milliseconds: 15),
        ],
      );
      addTearDown(engine.dispose);

      await repo.save(_sampleVisit('v2'));
      await engine.syncAll();

      // Wait for the two scheduled backoff retries to finish.
      await Future<void>.delayed(const Duration(milliseconds: 100));

      final saved = await repo.find('v2');
      expect(remote.attempts, 3);
      expect(saved?.syncStatus, SyncStatus.synced);
    });

    test(
      'stops after maxAttempts failures and succeeds after manual retry',
      () async {
        final repo = _InMemoryVisitRepository();
        final remote = FakeSyncDataSource(latency: Duration.zero)
          ..simulateServerError = true;
        final engine = SyncEngine(
          repository: repo,
          remote: remote,
          backoff: const [
            Duration(milliseconds: 10),
            Duration(milliseconds: 15),
          ],
        );
        addTearDown(engine.dispose);

        await repo.save(_sampleVisit('v3'));
        await engine.syncAll();

        // Allow all automatic retries to exhaust.
        await Future<void>.delayed(const Duration(milliseconds: 100));

        final failed = await repo.find('v3');
        expect(failed?.syncStatus, SyncStatus.failed);
        expect(failed?.retryCount, SyncEngine.maxAttempts);
        expect(remote.sendAttempts['v3'], SyncEngine.maxAttempts);

        // Once the server recovers, manual retry resets the budget and syncs.
        remote.simulateServerError = false;
        await engine.retry('v3');

        final recovered = await repo.find('v3');
        expect(recovered?.syncStatus, SyncStatus.synced);
        expect(recovered?.retryCount, 0);
        expect(remote.syncedIds, contains('v3'));
      },
    );

    test('skips syncing while offline and flushes queue when back online', () async {
      final repo = _InMemoryVisitRepository();
      final remote = FakeSyncDataSource(latency: Duration.zero);
      final engine = SyncEngine(repository: repo, remote: remote);
      addTearDown(engine.dispose);

      engine.setOffline(true);
      await repo.save(_sampleVisit('v4'));
      await engine.syncAll();

      expect((await repo.find('v4'))?.syncStatus, SyncStatus.pending);
      expect(remote.syncedIds, isEmpty);

      engine.setOffline(false);
      await engine.syncAll();

      expect((await repo.find('v4'))?.syncStatus, SyncStatus.synced);
      expect(remote.syncedIds, contains('v4'));
    });

    test('serializes and deserializes Visit with deviceId for Firestore', () {
      final visit = _sampleVisit('v5');
      const device = DeviceMetadata(
        deviceId: 'ios-device-abc',
        platform: 'ios',
        model: 'iPhone 15 Pro (iPhone16,1)',
        osVersion: 'iOS 18.0',
        isPhysicalDevice: true,
      );
      final doc = FirestoreSyncDataSource.toDocument(visit, device: device);

      expect(doc['id'], 'v5');
      expect(doc['shopName'], 'Corner Mart');
      expect(doc['outcome'], 'orderPlaced');
      expect(doc['note'], 'Restocked beverages');
      expect(doc['createdAt'], isA<Timestamp>());
      expect(doc['syncedAt'], isA<FieldValue>());
      expect(doc['deviceId'], 'ios-device-abc');
      expect(doc['device'], {
        'deviceId': 'ios-device-abc',
        'platform': 'ios',
        'model': 'iPhone 15 Pro (iPhone16,1)',
        'osVersion': 'iOS 18.0',
        'isPhysicalDevice': true,
      });

      final restored = FirestoreSyncDataSource.fromDocument('v5', doc);
      expect(restored, isNotNull);
      expect(restored!.id, 'v5');
      expect(restored.shopName, 'Corner Mart');
      expect(restored.outcome, VisitOutcome.orderPlaced);
      expect(restored.syncStatus, SyncStatus.synced);
    });

    test('encodes and restores shop-front photo via base64', () async {
      final tempDir = Directory.systemTemp.createTempSync('field_log_photo_');
      addTearDown(() async {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      final store = PhotoStore(directoryProvider: () async => tempDir);

      final sourceFile = File('${tempDir.path}/source.jpg');
      final originalBytes = <int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 4];
      await sourceFile.writeAsBytes(originalBytes);

      final savedName = await store.persist(sourceFile.path);
      final encoded = await store.readAsBase64(savedName);
      expect(encoded, isNotNull);

      final doc = FirestoreSyncDataSource.toDocument(
        _sampleVisit('v6'),
        photoBase64: encoded,
      );
      expect(doc['photoBase64'], encoded);

      final restoredDir = Directory('${tempDir.path}/restored');
      final restoredStore = PhotoStore(
        directoryProvider: () async => restoredDir,
      );
      final restoredName = await restoredStore.persistBase64(
        encoded!,
        preferredName: savedName,
      );
      expect(restoredName, savedName);

      final restoredFile = await restoredStore.resolve(restoredName!);
      expect(await restoredFile.readAsBytes(), originalBytes);
    });
  });
}
