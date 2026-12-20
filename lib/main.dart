import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'data/fake_sync_data_source.dart';
import 'data/firestore_sync_data_source.dart';
import 'data/local_visit_data_source.dart';
import 'data/photo_store.dart';
import 'data/remote_sync_data_source.dart';
import 'data/sync_engine.dart';
import 'data/visit_repository_impl.dart';
import 'firebase_options.dart';
import 'presentation/screens/todays_visits_screen.dart';
import 'presentation/visits_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final photos = PhotoStore();
  String? firebaseProjectId;
  RemoteSyncDataSource syncTarget = FakeSyncDataSource();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    // Keep SQLite as the single offline source of truth so SyncEngine can
    // explicitly track Pending / Syncing / Failed states and retries.
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: false,
    );
    firebaseProjectId = Firebase.app().options.projectId;
    syncTarget = FirestoreSyncDataSource(photos: photos);
  } catch (e) {
    debugPrint(
      'Firebase unavailable ($e). Falling back to local stub sync. '
      'Run a full rebuild (flutter clean && flutter run) after adding native plugins.',
    );
  }
  final databasePath = p.join(await getDatabasesPath(), 'field_log.db');
  final local = LocalVisitDataSource(
    factory: databaseFactory,
    databasePath: databasePath,
  );
  final repository = VisitRepositoryImpl(local);
  final remote = FaultInjectingSyncDataSource(syncTarget);
  final controller = VisitsController(
    repository: repository,
    engine: SyncEngine(repository: repository, remote: remote),
    remote: remote,
    photos: photos,
    firebaseProjectId: firebaseProjectId,
    cloudConnected: firebaseProjectId != null,
  );
  runApp(FieldLogApp(controller: controller));
  unawaited(controller.initialize());
}

class FieldLogApp extends StatefulWidget {
  const FieldLogApp({super.key, required this.controller});
  final VisitsController controller;

  @override
  State<FieldLogApp> createState() => _FieldLogAppState();
}

class _FieldLogAppState extends State<FieldLogApp> {
  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff18352f);
    const green = Color(0xff176b56);
    return MaterialApp(
      title: 'FieldLog',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: green,
          surface: const Color(0xfffaf9f5),
        ),
        scaffoldBackgroundColor: const Color(0xfffaf9f5),
        appBarTheme: const AppBarTheme(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            color: ink,
            fontSize: 34,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.4,
          ),
          titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
      ),
      home: TodaysVisitsScreen(controller: widget.controller),
    );
  }
}
