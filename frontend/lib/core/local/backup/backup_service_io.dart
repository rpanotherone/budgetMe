import 'dart:io';

import 'package:spenticals/core/local/backup/backup_models.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/profiles/open_database_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// Writes a consistent copy of a profile's database for the user to keep, and puts such a copy back.
///
/// The backup is the profile's plain SQLite file (made with `VACUUM INTO`, so it is complete even while the app is
/// running). It is NOT encrypted: anyone who gets the file can read it, so the UI tells the user to keep it private.
class BackupService {
  BackupService({Future<File> Function(String profileId)? profileFile})
      : _profileFile = profileFile ?? profileDatabaseFile;

  final Future<File> Function(String profileId) _profileFile;

  /// The schema version of the app's database; a newer backup cannot be read by this build.
  static const int supportedSchemaVersion = 1;

  static const List<String> _requiredTables = <String>[
    'local_meta',
    'categories',
    'category_settings',
    'plans',
    'budget_allocations',
    'transactions',
  ];

  /// Writes `spenticals-backup-<name>-<yyyy-MM-dd>.sqlite` into the temporary folder and returns it.
  Future<BackupFile> createBackup(AppDatabase db, String profileName,
      {DateTime? now, Directory? directory}) async {
    final dir = directory ?? await getTemporaryDirectory();
    final day = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    final safe = profileName
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fileName =
        'spenticals-backup-${safe.isEmpty ? 'profile' : safe}-$day.sqlite';
    final file = File(p.join(dir.path, fileName));
    if (await file.exists()) await file.delete();
    // VACUUM INTO writes a fresh, defragmented, fully committed copy (WAL content included).
    await db.customStatement('VACUUM INTO ?', <Object>[file.path]);
    return BackupFile(path: file.path, fileName: fileName);
  }

  /// Checks that [path] is a Spenticals backup this build can restore and counts what is in it.
  /// Throws [BackupException] (with a message for the user) otherwise. Opens the file read-only.
  Future<BackupInfo> inspect(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw const BackupException('That file could not be found.');
    }
    sql.Database db;
    try {
      db = sql.sqlite3.open(path, mode: sql.OpenMode.readOnly);
    } catch (_) {
      throw const BackupException('That file is not a Spenticals backup.');
    }
    try {
      try {
        final check = db.select('PRAGMA integrity_check');
        if (check.isEmpty || check.first.values.first != 'ok') {
          throw const BackupException(
              'That backup is damaged and cannot be restored.');
        }
      } on sql.SqliteException {
        throw const BackupException('That file is not a Spenticals backup.');
      }
      final tables = db
          .select("SELECT name FROM sqlite_master WHERE type = 'table'")
          .map((r) => r['name'] as String)
          .toSet();
      if (!_requiredTables.every(tables.contains)) {
        throw const BackupException('That file is not a Spenticals backup.');
      }
      final version =
          db.select('PRAGMA user_version').first.values.first as int;
      if (version > supportedSchemaVersion) {
        throw const BackupException(
            'That backup was made by a newer version of Spenticals. Update the app and try again.');
      }
      final hasGroup = db
          .select("SELECT 1 FROM local_meta WHERE key = 'group_id'")
          .isNotEmpty;
      if (!hasGroup) {
        throw const BackupException('That file is not a Spenticals backup.');
      }
      int count(String q) => db.select(q).first.values.first as int;
      return BackupInfo(
        transactions: count(
            'SELECT COUNT(*) FROM transactions WHERE deleted_at IS NULL'),
        plans: count('SELECT COUNT(*) FROM plans WHERE deleted_at IS NULL'),
        customCategories: count(
            'SELECT COUNT(*) FROM categories WHERE is_system = 0 AND deleted_at IS NULL'),
      );
    } finally {
      db.close();
    }
  }

  /// Replaces the profile's database file with the backup. The caller must have closed the profile's open database.
  /// The old file is kept next to it as `data.sqlite.before-restore` (one copy, replaced on the next restore).
  Future<void> replaceProfileFile(String profileId, String backupPath) async {
    await inspect(backupPath);
    final target = await _profileFile(profileId);
    final keep = File('${target.path}.before-restore');
    if (await target.exists()) {
      if (await keep.exists()) await keep.delete();
      await target.copy(keep.path);
    }
    // Stale write-ahead files of the old database must not be applied to the restored one.
    for (final suffix in <String>['-wal', '-shm', '-journal']) {
      final stale = File('${target.path}$suffix');
      if (await stale.exists()) await stale.delete();
    }
    await File(backupPath).copy(target.path);
  }
}
