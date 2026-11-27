import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../theme/theme_controller.dart';

/// Manages the local SQLite database storing cached API snapshots and the
/// ordered attendance synchronization outbox.
class AppDatabase {
  AppDatabase._(this.db);

  /// Underlying opened SQLite database handle.
  final Database db;

  static const int _version = 1;

  /// Default on-device SQLite filename.
  static const String defaultFileName = 'shiftsync.db';

  /// Opens (and initializes if needed) the SQLite database.
  ///
  /// Supply [customPath] and [factory] in unit tests to run against isolated
  /// temporary SQLite files via `sqflite_common_ffi`.
  static Future<AppDatabase> open({
    String? customPath,
    DatabaseFactory? factory,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final path =
        customPath ?? p.join(await dbFactory.getDatabasesPath(), defaultFileName);

    final database = await dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: _onCreate,
      ),
    );
    return AppDatabase._(database);
  }

  static Future<void> _onCreate(Database db, int version) async {
    // Key-value JSON cache for read-through snapshots and local preferences.
    await db.execute('''
      CREATE TABLE cache_kv (
        key TEXT PRIMARY KEY,
        json_value TEXT NOT NULL,
        updated_at_utc TEXT NOT NULL
      )
    ''');

    // Ordered outbox for offline-first check-in and check-out events.
    await db.execute('''
      CREATE TABLE attendance_outbox (
        seq INTEGER PRIMARY KEY AUTOINCREMENT,
        event_id TEXT NOT NULL UNIQUE,
        type TEXT NOT NULL,
        work_date TEXT NOT NULL,
        occurred_at_utc TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        accuracy_meters REAL NOT NULL,
        sync_status TEXT NOT NULL,
        reject_reason TEXT,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at_utc TEXT NOT NULL
      )
    ''');

    // Database-level guard preventing duplicate active events for the same
    // (work_date, type) pair while still preserving rejected audit records.
    await db.execute('''
      CREATE UNIQUE INDEX idx_outbox_active_day_type
      ON attendance_outbox(work_date, type)
      WHERE sync_status != 'rejected'
    ''');
  }

  /// Clears all cached records and outbox entries in a transaction.
  Future<void> clearAll() async {
    await db.transaction((txn) async {
      await txn.delete('attendance_outbox');
      await txn.delete('cache_kv');
    });
  }

  /// Closes the underlying SQLite connection.
  Future<void> close() => db.close();
}

/// SQLite-backed implementation of [ThemePreferenceStore] reusing `cache_kv`.
class SqliteThemePreferenceStore implements ThemePreferenceStore {
  /// Creates a preference store backed by [_db].
  SqliteThemePreferenceStore(this._db);

  final AppDatabase _db;
  static const _key = 'pref_theme_mode';

  @override
  Future<ThemeMode?> readThemeMode() async {
    final rows = await _db.db.query(
      'cache_kv',
      where: 'key = ?',
      whereArgs: [_key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['json_value'] as String;
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => null,
    };
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    await _db.db.insert(
      'cache_kv',
      {
        'key': _key,
        'json_value': mode == ThemeMode.dark ? 'dark' : 'light',
        'updated_at_utc': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
