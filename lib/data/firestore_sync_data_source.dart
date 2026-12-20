import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/sync_status.dart';
import '../domain/visit.dart';
import '../domain/visit_outcome.dart';
import 'device_info_provider.dart';
import 'photo_store.dart';
import 'remote_sync_data_source.dart';

/// Syncs visits to Cloud Firestore using the visit's UUID as the document ID
/// so retries are idempotent and never create duplicate records.
class FirestoreSyncDataSource implements RemoteSyncDataSource {
  FirestoreSyncDataSource({
    this.firestore,
    this.photos,
    DeviceInfoProvider? deviceInfo,
    this.collectionPath = 'visits',
    this.timeout = const Duration(seconds: 10),
  }) : _deviceInfo = deviceInfo ?? DeviceInfoProvider();

  final FirebaseFirestore? firestore;
  final PhotoStore? photos;
  final DeviceInfoProvider _deviceInfo;
  final String collectionPath;
  final Duration timeout;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  static Map<String, Object?> toDocument(
    Visit visit, {
    DeviceMetadata? device,
    String? photoBase64,
  }) => {
    'id': visit.id,
    'shopName': visit.shopName,
    'outcome': visit.outcome.name,
    'note': visit.note,
    'photoName': visit.photoName,
    'photoBase64': ?photoBase64,
    'createdAt': Timestamp.fromDate(visit.createdAt.toUtc()),
    'syncedAt': FieldValue.serverTimestamp(),
    if (device != null) ...{
      'deviceId': device.deviceId,
      'device': device.toMap(),
    },
  };

  static Visit? fromDocument(
    String docId,
    Map<String, Object?> data, {
    String? restoredPhotoName,
  }) {
    final shopName = data['shopName'];
    final outcomeName = data['outcome'];
    final rawCreatedAt = data['createdAt'];
    if (shopName is! String || outcomeName is! String) return null;

    final outcome = VisitOutcome.values.cast<VisitOutcome?>().firstWhere(
      (value) => value?.name == outcomeName,
      orElse: () => null,
    );
    if (outcome == null) return null;

    final DateTime createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate().toLocal();
    } else if (rawCreatedAt is int) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawCreatedAt);
    } else {
      return null;
    }

    return Visit(
      id: (data['id'] as String?) ?? docId,
      shopName: shopName,
      outcome: outcome,
      note: data['note'] as String?,
      photoName: restoredPhotoName ?? data['photoName'] as String?,
      createdAt: createdAt,
      syncStatus: SyncStatus.synced,
    );
  }

  @override
  Future<void> send(Visit visit) async {
    final device = await _deviceInfo.getMetadata();
    String? photoBase64;
    if (visit.photoName != null && photos != null) {
      photoBase64 = await photos!.readAsBase64(visit.photoName!);
    }
    await _db
        .collection(collectionPath)
        .doc(visit.id)
        .set(
          toDocument(visit, device: device, photoBase64: photoBase64),
          SetOptions(merge: true),
        )
        .timeout(timeout);
  }

  @override
  Future<List<Visit>> fetchForCurrentDevice() async {
    final device = await _deviceInfo.getMetadata();
    final snapshot = await _db
        .collection(collectionPath)
        .where('deviceId', isEqualTo: device.deviceId)
        .get()
        .timeout(timeout);
    final visits = <Visit>[];
    for (final doc in snapshot.docs) {
      final data = doc.data();
      String? restoredPhotoName;
      final photoBase64 = data['photoBase64'];
      if (photoBase64 is String && photoBase64.isNotEmpty && photos != null) {
        restoredPhotoName = await photos!.persistBase64(
          photoBase64,
          preferredName: data['photoName'] as String?,
        );
      }
      final visit = fromDocument(
        doc.id,
        data,
        restoredPhotoName: restoredPhotoName,
      );
      if (visit != null) visits.add(visit);
    }
    return visits;
  }
}
