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

  /// Schema 2. False: data on this phone. True: data on the server, signed in as [email].
  BoolColumn get online => boolean().withDefault(const Constant(false))();
  TextColumn get email => text().nullable()();

  /// When an offline profile was upgraded; its old data file is deleted some time after this.
  IntColumn get upgradedAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => <Column>{id};
}

@DriftDatabase(tables: <Type>[Profiles])
class RegistryDatabase extends _$RegistryDatabase {
  RegistryDatabase(super.e);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) {
            await m.addColumn(profiles, profiles.online);
            await m.addColumn(profiles, profiles.email);
            await m.addColumn(profiles, profiles.upgradedAt);
          }
        },
      );
}
