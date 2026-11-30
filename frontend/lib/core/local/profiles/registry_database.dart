import 'package:drift/drift.dart';

part 'registry_database.g.dart';

/// The profiles of this device. The registry is a separate small database; each profile's data lives in its own
/// file (see `openProfileDatabase`).
@DataClassName('ProfileRecord')
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text()();

  /// `pbkdf2-sha256$iterations$salt$hash` (see `PinHasher`). Never the PIN.
  TextColumn get pinHash => text()();
  TextColumn get avatar => text().nullable()();
  IntColumn get createdAt => integer()();
  IntColumn get lastOpenedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DriftDatabase(tables: <Type>[Profiles])
class RegistryDatabase extends _$RegistryDatabase {
  RegistryDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
