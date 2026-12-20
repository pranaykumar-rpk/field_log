import 'package:flutter/material.dart';

import '../../domain/sync_status.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({super.key, required this.status});
  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, icon, foreground, background) = switch (status) {
      SyncStatus.pending => (
        'Pending', Icons.schedule, const Color(0xff76510a), const Color(0xffffedc2)
      ),
      SyncStatus.syncing => (
        'Syncing', Icons.sync, const Color(0xff24558b), const Color(0xffdceafa)
      ),
      SyncStatus.synced => (
        'Synced', Icons.check_circle_outline, const Color(0xff176b56), const Color(0xffdcefe4)
      ),
      SyncStatus.failed => (
        'Failed', Icons.error_outline, const Color(0xffa3312b), const Color(0xffffe2dd)
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: foreground, fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
