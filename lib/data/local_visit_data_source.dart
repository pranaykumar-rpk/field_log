import 'package:sqflite/sqflite.dart';

/// Owns the database connection. A factory and path can be supplied in tests.
class LocalVisitDataSource {
  LocalVisitDataSource({required this.factory, required this.databasePath});

  final DatabaseFactory factory;
  final String databasePath;
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database => _database != null
      ? Future.value(_database)
      : _opening ??= _open();

  Future<Database> _open() async {
    try {
      final db = await factory.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE visits (
                id TEXT PRIMARY KEY,
                shop_name TEXT NOT NULL,
                outcome TEXT NOT NULL,
                note TEXT,
                photo_name TEXT,
                created_at INTEGER NOT NULL,
                sync_status TEXT NOT NULL,
                retry_count INTEGER NOT NULL DEFAULT 0
              )
            ''');
            await db.execute(
              'CREATE INDEX visits_created_at ON visits(created_at)',
            );
            await db.execute('''
              CREATE TABLE IF NOT EXISTS app_meta (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )
            ''');
          },
          onOpen: (db) async {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS app_meta (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )
            ''');
          },
        ),
      );
      _database = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  Future<void> insert(Map<String, Object?> row) async {
    await (await database).insert('visits', row);
  }

  Future<void> insertIfAbsent(Map<String, Object?> row) async {
    await (await database).insert(
      'visits',
      row,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<bool> hasAnyVisits() async {
    final rows = await (await database).query(
      'visits',
      columns: ['id'],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<String?> getMeta(String key) async {
    final rows = await (await database).query(
      'app_meta',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setMeta(String key, String value) async {
    await (await database).insert(
      'app_meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, Object?>>> between(int start, int end) async {
    return (await database).query(
      'visits',
      where: 'created_at >= ? AND created_at < ?',
      whereArgs: [start, end],
      orderBy: 'created_at DESC, id DESC',
    );
  }

  Future<List<Map<String, Object?>>> queue() async {
    return (await database).query(
      'visits',
      where: 'sync_status IN (?, ?)',
      whereArgs: ['pending', 'failed'],
      orderBy: 'created_at ASC, id ASC',
    );
  }

  Future<Map<String, Object?>?> find(String id) async {
    final rows = await (await database).query(
      'visits',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> updateSync(String id, String status, int retryCount) async {
    await (await database).update(
      'visits',
      {'sync_status': status, 'retry_count': retryCount},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> recoverInterruptedSyncs() async {
    await (await database).update(
      'visits',
      {'sync_status': 'pending'},
      where: 'sync_status = ?',
      whereArgs: ['syncing'],
    );
  }

  Future<void> close() async {
    final db = _database ?? (_opening == null ? null : await _opening);
    await db?.close();
    _database = null;
  }
}
