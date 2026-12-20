# FieldLog

An offline-first Flutter app for field agents visiting small shops where signal comes and goes. Visits are saved locally to SQLite first, survive app restarts, and sync to Cloud Firestore with automatic retry and backoff.

## Quick Start

Requires Flutter (Dart `>=3.8.0`) with an iOS Simulator, Android Emulator, or connected device.

```bash
flutter pub get && flutter run
```

Run static analysis and the test suite:

```bash
flutter analyze && flutter test
```

> **Tip when running in an IDE debugger:** If you see a Pigeon/Firebase channel pause on first run, do a full stop and rebuild (`flutter clean && flutter pub get && flutter run`) so native Firebase plugins are compiled into the app, and uncheck **Uncaught Exceptions** / **All Exceptions** in the Breakpoints panel.

## What's Included

- **Two screens**:
  - **Today's Visits** (`lib/presentation/screens/todays_visits_screen.dart`): lists visits logged on the current local day with a live **Firebase Cloud Firestore status banner**, per-visit sync badges (`Pending`, `Syncing`, `Synced`, `Failed`), manual **Retry** on failed visits, and a **Sync Now** action.
  - **Log a Visit** (`lib/presentation/screens/log_visit_screen.dart`): form for shop name, outcome (`Order Placed`, `Follow-up Needed`, `No Order`, `Shop Closed`), optional note, and optional shop-front photo.
- **Offline-first persistence**: visits are written to SQLite (`sqflite`) before any network call. On startup, any visit left in `syncing` from an interrupted run is automatically reset to `pending` so nothing is silently stuck.
- **Cloud Firestore sync** (`lib/data/firestore_sync_data_source.dart`): writes each visit idempotently to `visits/{visit.id}` with a 10s timeout and device metadata (`deviceId`, platform, model, OS version). Firestore's built-in persistence is disabled so SQLite remains the single offline source of truth and `SyncEngine` explicitly surfaces `Pending` / `Syncing` / `Failed` states and retries.
- **Device-scoped first-install cloud restore**: on a fresh install with an empty local database, the app prompts once to pull previous visits synced to Cloud Firestore from the same device (`where('deviceId', isEqualTo: currentDeviceId)`), isolating each device's data.
- **Shop-front photos** (`lib/data/photo_store.dart`): optional photo via camera or gallery, persisted locally in app support storage and synced inline as a compact base64 string in Firestore (capped safely under Firestore's 1 MiB document limit) so pulled visits also restore their photos without requiring Firebase Storage.
- **Sync & retry engine** (`lib/data/sync_engine.dart`): syncs queued visits in FIFO order with per-visit locking, automatic retries with backoff (`1s`, `2s`, up to 3 attempts), pause/resume across offline transitions, and manual retry with a fresh attempt budget.
- **Demo Controls**: built-in **Offline Mode** and **Simulate Server Error** toggles at the top of Today's Visits so you can test offline logging, transient failures, backoff retries, and recovery without toggling airplane mode.
- **Tests**: 12 automated tests covering sync/retry logic and base64 photo round-trip (`test/sync_engine_test.dart`), SQLite persistence, restart recovery, and first-launch flags (`test/visit_repository_test.dart`), and end-to-end widget flows (`test/widget_test.dart`).

## Architecture

```
lib/
├── domain/        # Visit model, VisitOutcome, SyncStatus, VisitRepository interface
├── data/          # SQLite LocalVisitDataSource, VisitRepositoryImpl, SyncEngine,
│                  # FirestoreSyncDataSource, FakeSyncDataSource, DeviceInfoProvider, PhotoStore
└── presentation/  # VisitsController (ChangeNotifier), screens, widgets
```

The SQLite database is the single source of truth. `VisitsController` writes locally first, refreshes the UI immediately, and triggers `SyncEngine` in the background when online.

## One Thing I'd Change

Right now, `SyncEngine` drives automatic retries using in-memory `Timer`s (`1s`, `2s`). If I were to redo this, I'd persist `next_retry_at` in SQLite so scheduled retries survive app restarts accurately, and pair it with Firebase Auth so Firestore security rules can scope `visits` per authenticated field agent rather than by device ID.

## What I'd Do Next

- **Real connectivity & background sync**: wire up `connectivity_plus` to trigger `syncAll()` automatically when real network returns, plus OS background tasks (`workmanager` / `BGTaskScheduler`) for syncing while the app is backgrounded.
- **Move photos to Firebase Storage**: replace inline base64 photo storage in Firestore documents with Firebase Storage uploads and download URLs for full-resolution images and smaller documents.
- **Authentication & Firestore rules**: add Firebase Auth and per-agent security rules on the `visits` collection.
- **Visit history & editing**: add a past-days view/filter and allow editing or deleting unsynced visits, plus full-screen photo preview.
- **Screen recording**: record a short walkthrough of offline logging, simulated failure/retry, and app restart persistence and link it here.
