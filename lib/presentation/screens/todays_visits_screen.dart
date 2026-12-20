import 'dart:async';

import 'package:flutter/material.dart';

import '../visits_controller.dart';
import '../widgets/cloud_sync_banner.dart';
import '../widgets/demo_controls.dart';
import '../widgets/visit_card.dart';
import 'log_visit_screen.dart';

class TodaysVisitsScreen extends StatefulWidget {
  const TodaysVisitsScreen({super.key, required this.controller});
  final VisitsController controller;

  @override
  State<TodaysVisitsScreen> createState() => _TodaysVisitsScreenState();
}

class _TodaysVisitsScreenState extends State<TodaysVisitsScreen>
    with WidgetsBindingObserver {
  bool _restoreDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_maybePromptCloudRestore);
    _maybePromptCloudRestore();
  }

  void _maybePromptCloudRestore() {
    if (_restoreDialogOpen || !widget.controller.shouldOfferCloudRestore) {
      return;
    }
    _restoreDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_showCloudRestoreDialog());
    });
  }

  Future<void> _showCloudRestoreDialog() async {
    if (!mounted) {
      _restoreDialogOpen = false;
      return;
    }
    final shouldPull = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.cloud_download_outlined,
          color: Color(0xff176b56),
          size: 32,
        ),
        title: const Text('Restore previous visits?'),
        content: const Text(
          'This looks like a fresh install. Would you like to check Cloud '
          'Firestore and pull any previous visits uploaded from this device?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Skip'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Pull from Cloud'),
          ),
        ],
      ),
    );
    _restoreDialogOpen = false;
    if (!mounted) return;
    if (shouldPull == true) {
      final count = await widget.controller.pullFromCloud();
      if (!mounted) return;
      final message = switch (count) {
        null => 'Could not pull visits from Cloud Firestore.',
        0 => 'No previous cloud visits found for this device.',
        1 => 'Restored 1 visit for this device from Cloud Firestore.',
        final n => 'Restored $n visits for this device from Cloud Firestore.',
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } else {
      await widget.controller.dismissCloudRestorePrompt();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.refresh());
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_maybePromptCloudRestore);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String _dateLabel(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[date.weekday - 1]}, ${months[date.month - 1]} ${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text(
            'FieldLog',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            TextButton.icon(
              onPressed: controller.offline ? null : controller.syncNow,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                disabledForegroundColor: Colors.white54,
              ),
              icon: const Icon(Icons.sync),
              label: const Text('Sync Now'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            DemoControls(controller: controller),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 100),
                children: [
                  Text(
                    _dateLabel(DateTime.now()).toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xff456252),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    "Today's Visits",
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${controller.visits.length} ${controller.visits.length == 1 ? 'visit' : 'visits'} logged today',
                    style: const TextStyle(color: Color(0xff52655c)),
                  ),
                  const SizedBox(height: 16),
                  CloudSyncBanner(controller: controller),
                  if (controller.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        controller.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  if (controller.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (controller.visits.isEmpty)
                    const _EmptyState()
                  else
                    for (final visit in controller.visits)
                      VisitCard(visit: visit, controller: controller),
                ],
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LogVisitScreen(controller: controller),
            ),
          ),
          icon: const Icon(Icons.add),
          label: const Text('Log a Visit'),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xffdce3da)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xffe8eee6),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.storefront_outlined,
              size: 36,
              color: Color(0xff176b56),
            ),
          ),
          const SizedBox(height: 16),
          Text('No visits yet', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text(
            'Log your first shop visit to keep a record, even when you are offline.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xff52655c)),
          ),
        ],
      ),
    );
  }
}
