import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/sync_status.dart';
import '../../domain/visit.dart';
import '../visits_controller.dart';
import 'sync_status_badge.dart';

class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit, required this.controller});
  final Visit visit;
  final VisitsController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xffdce3da)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    visit.shopName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                SyncStatusBadge(status: visit.syncStatus),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${visit.outcome.label}  ·  ${TimeOfDay.fromDateTime(visit.createdAt).format(context)}',
              style: const TextStyle(color: Color(0xff456252), fontWeight: FontWeight.w600),
            ),
            if (visit.note != null) ...[
              const SizedBox(height: 10),
              Text(visit.note!, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            if (visit.photoName != null) ...[
              const SizedBox(height: 12),
              FutureBuilder<File>(
                future: controller.photos.resolve(visit.photoName!),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox.shrink();
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      snapshot.data!,
                      width: 76,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                    ),
                  );
                },
              ),
            ],
            if (visit.syncStatus == SyncStatus.failed)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => controller.retry(visit.id),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
