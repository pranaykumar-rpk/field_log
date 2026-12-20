import 'package:field_log/data/fake_sync_data_source.dart';
import 'package:field_log/data/photo_store.dart';
import 'package:field_log/data/remote_sync_data_source.dart';
import 'package:field_log/data/sync_engine.dart';
import 'package:field_log/domain/sync_status.dart';
import 'package:field_log/domain/visit.dart';
import 'package:field_log/domain/visit_outcome.dart';
import 'package:field_log/domain/visit_repository.dart';
import 'package:field_log/main.dart';
import 'package:field_log/presentation/visits_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepository implements VisitRepository {
  _FakeRepository({this.promptedCloudRestore = true});

  final Map<String, Visit> _store = {};
  bool promptedCloudRestore;

  @override
  Future<void> save(Visit visit) async => _store[visit.id] = visit;

  @override
  Future<void> saveIfAbsent(Visit visit) async =>
      _store.putIfAbsent(visit.id, () => visit);

  @override
  Future<List<Visit>> forLocalDay(DateTime day) async => _store.values.toList();

  @override
  Future<List<Visit>> syncQueue() async => _store.values
      .where(
        (v) =>
            v.syncStatus == SyncStatus.pending ||
            v.syncStatus == SyncStatus.failed,
      )
      .toList();

  @override
  Future<Visit?> find(String id) async => _store[id];

  @override
  Future<bool> hasAnyVisits() async => _store.isNotEmpty;

  @override
  Future<void> updateSync(String id, SyncStatus status, int retryCount) async {
    final existing = _store[id];
    if (existing != null) {
      _store[id] = existing.withSync(status: status, retryCount: retryCount);
    }
  }

  @override
  Future<void> recoverInterruptedSyncs() async {}

  @override
  Future<bool> hasPromptedCloudRestore() async => promptedCloudRestore;

  @override
  Future<void> markCloudRestorePrompted() async => promptedCloudRestore = true;
}

void main() {
  testWidgets('logs a visit from the form and displays it on Today\'s Visits', (
    tester,
  ) async {
    final repo = _FakeRepository(promptedCloudRestore: true);
    final remote = FaultInjectingSyncDataSource(
      FakeSyncDataSource(latency: Duration.zero),
    );
    final controller = VisitsController(
      repository: repo,
      engine: SyncEngine(repository: repo, remote: remote),
      remote: remote,
      photos: PhotoStore(),
    );
    await controller.initialize();

    await tester.pumpWidget(FieldLogApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text("Today's Visits"), findsOneWidget);
    expect(find.text('Firebase Cloud Firestore Connected'), findsOneWidget);
    expect(find.text('No visits yet'), findsOneWidget);

    await tester.tap(find.text('Log a Visit'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, 'Corner Store');
    await tester.enterText(
      find.byType(TextFormField).last,
      'Ordered 2 cases',
    );
    await tester.scrollUntilVisible(
      find.text('Save Visit'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Visit'));
    await tester.pumpAndSettle();

    expect(find.text('Corner Store'), findsOneWidget);
    expect(find.text('Synced'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('prompts on first install and pulls device-specific cloud visits', (
    tester,
  ) async {
    final repo = _FakeRepository(promptedCloudRestore: false);
    final fakeRemote = FakeSyncDataSource(latency: Duration.zero)
      ..cloudVisits.add(
        Visit(
          id: 'cloud-1',
          shopName: 'Restored Bakery',
          outcome: VisitOutcome.orderPlaced,
          note: 'From previous install',
          createdAt: DateTime.now(),
          syncStatus: SyncStatus.synced,
        ),
      );
    final remote = FaultInjectingSyncDataSource(fakeRemote);
    final controller = VisitsController(
      repository: repo,
      engine: SyncEngine(repository: repo, remote: remote),
      remote: remote,
      photos: PhotoStore(),
    );
    await controller.initialize();

    await tester.pumpWidget(FieldLogApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Restore previous visits?'), findsOneWidget);
    await tester.tap(find.text('Pull from Cloud'));
    await tester.pumpAndSettle();

    expect(find.text('Restored Bakery'), findsOneWidget);
    expect(find.text('Synced'), findsOneWidget);
    expect(await repo.hasPromptedCloudRestore(), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
