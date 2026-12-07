import 'package:spenticals/core/local/backup/backup_models.dart';
import 'package:spenticals/core/local/db/app_database.dart';

/// Web has no on-device database, so there is nothing to back up.
class BackupService {
  BackupService({Object? profileFile});

  Future<BackupFile> createBackup(AppDatabase db, String profileName,
          {DateTime? now, Object? directory}) =>
      throw UnsupportedError('Backups need the on-device app');

  Future<BackupInfo> inspect(String path) =>
      throw UnsupportedError('Backups need the on-device app');

  Future<void> replaceProfileFile(String profileId, String backupPath) =>
      throw UnsupportedError('Backups need the on-device app');
}
