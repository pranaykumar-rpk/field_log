import '../domain/visit.dart';
import 'remote_sync_data_source.dart';

class FakeSyncDataSource implements RemoteSyncDataSource {
  FakeSyncDataSource({this.latency = const Duration(milliseconds: 500)});

  final Duration latency;
  bool simulateServerError = false;
  final Set<String> syncedIds = {};
  final Map<String, int> sendAttempts = {};
  final List<Visit> cloudVisits = [];

  @override
  Future<void> send(Visit visit) async {
    sendAttempts.update(visit.id, (count) => count + 1, ifAbsent: () => 1);
    await Future<void>.delayed(latency);
    if (simulateServerError) throw StateError('Simulated server error');
    // A real server should also deduplicate using the visit ID.
    syncedIds.add(visit.id);
  }

  @override
  Future<List<Visit>> fetchForCurrentDevice() async {
    await Future<void>.delayed(latency);
    if (simulateServerError) throw StateError('Simulated server error');
    return List<Visit>.unmodifiable(cloudVisits);
  }
}
