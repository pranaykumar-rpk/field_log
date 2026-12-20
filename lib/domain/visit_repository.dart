import 'sync_status.dart';
import 'visit.dart';

abstract interface class VisitRepository {
  Future<void> save(Visit visit);
  Future<void> saveIfAbsent(Visit visit);
  Future<List<Visit>> forLocalDay(DateTime day);
  Future<List<Visit>> syncQueue();
  Future<Visit?> find(String id);
  Future<bool> hasAnyVisits();
  Future<void> updateSync(String id, SyncStatus status, int retryCount);
  Future<void> recoverInterruptedSyncs();
  Future<bool> hasPromptedCloudRestore();
  Future<void> markCloudRestorePrompted();
}
