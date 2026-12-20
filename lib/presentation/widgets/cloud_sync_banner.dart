import 'package:flutter/material.dart';

import '../visits_controller.dart';

class CloudSyncBanner extends StatelessWidget {
  const CloudSyncBanner({super.key, required this.controller});

  final VisitsController controller;

  @override
  Widget build(BuildContext context) {
    final offline = controller.offline;
    final cloudConnected = controller.cloudConnected;
    final total = controller.visits.length;
    final synced = controller.syncedCount;

    final accent = offline || !cloudConnected
        ? const Color(0xff76510a)
        : const Color(0xff176b56);
    final badgeBg = offline || !cloudConnected
        ? const Color(0xffffedc2)
        : const Color(0xffdcefe4);
    final title = offline
        ? 'Offline · Saving to local SQLite'
        : cloudConnected
        ? 'Firebase Cloud Firestore Connected'
        : 'Local Stub Sync · Rebuild to connect Firebase';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xffdce3da)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              offline || !cloudConnected
                  ? Icons.cloud_off_outlined
                  : Icons.cloud_done_outlined,
              size: 18,
              color: accent,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  total == 0
                      ? 'Visits save locally first, then sync to Firebase Cloud Storage'
                      : '$synced of $total today\'s ${total == 1 ? 'visit' : 'visits'} synced to Firebase Cloud Storage',
                  style: const TextStyle(
                    color: Color(0xff52655c),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
