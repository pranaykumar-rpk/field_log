import '../domain/visit.dart';

abstract interface class RemoteSyncDataSource {
  Future<void> send(Visit visit);
  Future<List<Visit>> fetchForCurrentDevice();
}

/// Wraps any [RemoteSyncDataSource] so Demo Controls can simulate server
/// failures without coupling [VisitsController] to a specific backend.
class FaultInjectingSyncDataSource implements RemoteSyncDataSource {
  FaultInjectingSyncDataSource(this.inner);

  final RemoteSyncDataSource inner;
  bool simulateServerError = false;

  @override
  Future<void> send(Visit visit) async {
    if (simulateServerError) {
      throw StateError('Simulated server error');
    }
    await inner.send(visit);
  }

  @override
  Future<List<Visit>> fetchForCurrentDevice() async {
    if (simulateServerError) {
      throw StateError('Simulated server error');
    }
    return inner.fetchForCurrentDevice();
  }
}
