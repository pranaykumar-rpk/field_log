import '../domain/sync_status.dart';
import '../domain/visit.dart';
import '../domain/visit_outcome.dart';
import '../domain/visit_repository.dart';
import 'local_visit_data_source.dart';

class VisitRepositoryImpl implements VisitRepository {
  VisitRepositoryImpl(this.local);
  final LocalVisitDataSource local;

  Map<String, Object?> _toRow(Visit visit) => {
    'id': visit.id,
    'shop_name': visit.shopName,
    'outcome': visit.outcome.name,
    'note': visit.note,
    'photo_name': visit.photoName,
    'created_at': visit.createdAt.millisecondsSinceEpoch,
    'sync_status': visit.syncStatus.name,
    'retry_count': visit.retryCount,
  };

  Visit _fromRow(Map<String, Object?> row) => Visit(
    id: row['id'] as String,
    shopName: row['shop_name'] as String,
    outcome: VisitOutcome.values.byName(row['outcome'] as String),
    note: row['note'] as String?,
    photoName: row['photo_name'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
    syncStatus: SyncStatus.values.byName(row['sync_status'] as String),
    retryCount: row['retry_count'] as int,
  );

  static const _cloudRestorePromptedKey = 'cloud_restore_prompted';

  @override
  Future<void> save(Visit visit) => local.insert(_toRow(visit));

  @override
  Future<void> saveIfAbsent(Visit visit) => local.insertIfAbsent(_toRow(visit));

  @override
  Future<bool> hasAnyVisits() => local.hasAnyVisits();

  @override
  Future<List<Visit>> forLocalDay(DateTime day) async {
    // Construct both midnights locally so daylight saving days work too.
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final rows = await local.between(
      start.millisecondsSinceEpoch,
      end.millisecondsSinceEpoch,
    );
    return rows.map(_fromRow).toList();
  }

  @override
  Future<List<Visit>> syncQueue() async =>
      (await local.queue()).map(_fromRow).toList();

  @override
  Future<Visit?> find(String id) async {
    final row = await local.find(id);
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<void> updateSync(String id, SyncStatus status, int retryCount) =>
      local.updateSync(id, status.name, retryCount);

  @override
  Future<void> recoverInterruptedSyncs() => local.recoverInterruptedSyncs();

  @override
  Future<bool> hasPromptedCloudRestore() async =>
      await local.getMeta(_cloudRestorePromptedKey) == '1';

  @override
  Future<void> markCloudRestorePrompted() =>
      local.setMeta(_cloudRestorePromptedKey, '1');
}
