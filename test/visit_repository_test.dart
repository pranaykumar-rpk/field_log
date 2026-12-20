import 'dart:io';

import 'package:field_log/data/local_visit_data_source.dart';
import 'package:field_log/data/visit_repository_impl.dart';
import 'package:field_log/domain/sync_status.dart';
import 'package:field_log/domain/visit.dart';
import 'package:field_log/domain/visit_outcome.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  group('VisitRepositoryImpl (SQLite persistence)', () {
    late Directory tempDir;
    late String dbPath;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('field_log_test_');
      dbPath = p.join(tempDir.path, 'field_log.db');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('persists visits across database close and reopen', () async {
      final firstLocal = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      final firstRepo = VisitRepositoryImpl(firstLocal);

      final visit = Visit(
        id: 'persist-1',
        shopName: 'Sunrise Grocer',
        outcome: VisitOutcome.followUpNeeded,
        note: 'Owner back at 3pm',
        photoName: 'front.jpg',
        createdAt: DateTime(2026, 6, 15, 9, 30),
      );
      await firstRepo.save(visit);
      await firstLocal.close();

      // Simulate app restart with a fresh data source on the same DB file.
      final secondLocal = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      addTearDown(secondLocal.close);
      final secondRepo = VisitRepositoryImpl(secondLocal);

      final loaded = await secondRepo.find('persist-1');
      expect(loaded, isNotNull);
      expect(loaded!.shopName, 'Sunrise Grocer');
      expect(loaded.outcome, VisitOutcome.followUpNeeded);
      expect(loaded.note, 'Owner back at 3pm');
      expect(loaded.photoName, 'front.jpg');
      expect(loaded.syncStatus, SyncStatus.pending);
    });

    test('filters visits to the requested local day', () async {
      final local = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      addTearDown(local.close);
      final repo = VisitRepositoryImpl(local);

      await repo.save(
        Visit(
          id: 'yesterday',
          shopName: 'Old Shop',
          outcome: VisitOutcome.noOrder,
          createdAt: DateTime(2026, 6, 14, 23, 55),
        ),
      );
      await repo.save(
        Visit(
          id: 'today-1',
          shopName: 'Morning Shop',
          outcome: VisitOutcome.orderPlaced,
          createdAt: DateTime(2026, 6, 15, 8, 0),
        ),
      );
      await repo.save(
        Visit(
          id: 'today-2',
          shopName: 'Afternoon Shop',
          outcome: VisitOutcome.shopClosed,
          createdAt: DateTime(2026, 6, 15, 14, 0),
        ),
      );

      final todays = await repo.forLocalDay(DateTime(2026, 6, 15, 12, 0));
      expect(todays.map((v) => v.id), ['today-2', 'today-1']);
    });

    test('recovers interrupted syncing visits back to pending on startup', () async {
      final local = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      addTearDown(local.close);
      final repo = VisitRepositoryImpl(local);

      await repo.save(
        Visit(
          id: 'interrupted',
          shopName: 'Main St Market',
          outcome: VisitOutcome.orderPlaced,
          createdAt: DateTime(2026, 6, 15, 11, 0),
          syncStatus: SyncStatus.syncing,
        ),
      );

      await repo.recoverInterruptedSyncs();

      final recovered = await repo.find('interrupted');
      expect(recovered?.syncStatus, SyncStatus.pending);
    });

    test('persists first-launch cloud restore prompt flag across restarts', () async {
      final firstLocal = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      final firstRepo = VisitRepositoryImpl(firstLocal);

      expect(await firstRepo.hasPromptedCloudRestore(), isFalse);
      await firstRepo.markCloudRestorePrompted();
      await firstLocal.close();

      final secondLocal = LocalVisitDataSource(
        factory: databaseFactoryFfi,
        databasePath: dbPath,
      );
      addTearDown(secondLocal.close);
      final secondRepo = VisitRepositoryImpl(secondLocal);

      expect(await secondRepo.hasPromptedCloudRestore(), isTrue);
    });
  });
}
