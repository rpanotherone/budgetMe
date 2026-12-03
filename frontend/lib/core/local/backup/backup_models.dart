/// A backup that was just written, ready to be shared.
class BackupFile {
  const BackupFile({required this.path, required this.fileName});

  final String path;
  final String fileName;
}

/// What a backup file contains (shown before it replaces the current data).
class BackupInfo {
  const BackupInfo({
    required this.transactions,
    required this.plans,
    required this.customCategories,
  });

  final int transactions;
  final int plans;
  final int customCategories;
}

/// A backup or restore problem with a message that is safe to show.
class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}
