import 'sync_status.dart';
import 'visit_outcome.dart';

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.createdAt,
    this.note,
    this.photoName,
    this.syncStatus = SyncStatus.pending,
    this.retryCount = 0,
  });

  final String id;
  final String shopName;
  final VisitOutcome outcome;
  final String? note;

  /// File name inside the app's persistent photo directory.
  final String? photoName;
  final DateTime createdAt;
  final SyncStatus syncStatus;
  final int retryCount;

  Visit withSync({required SyncStatus status, required int retryCount}) {
    return Visit(
      id: id,
      shopName: shopName,
      outcome: outcome,
      note: note,
      photoName: photoName,
      createdAt: createdAt,
      syncStatus: status,
      retryCount: retryCount,
    );
  }
}
