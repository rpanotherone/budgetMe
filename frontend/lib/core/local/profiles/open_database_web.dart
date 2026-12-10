import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';

/// The browser build keeps profiles in SQLite compiled to WebAssembly (web/sqlite3.wasm, web/drift_worker.js),
/// stored by the browser for this address. Used for testing with `DATA_SOURCE=local`; the released apps are phones.
final Uri _sqlite = Uri.parse('sqlite3.wasm');
final Uri _worker = Uri.parse('drift_worker.js');

String _profileName(String profileId) => 'spenticals_profile_$profileId';

QueryExecutor _open(String name) => LazyDatabase(() async {
      final result = await WasmDatabase.open(databaseName: name, sqlite3Uri: _sqlite, driftWorkerUri: _worker);
      return result.resolvedExecutor;
    });

Future<AppDatabase> openProfileDatabase(String profileId, {DateTime Function()? clock}) async =>
    AppDatabase(_open(_profileName(profileId)), clock: clock);

Future<RegistryDatabase> openRegistryDatabase() async => RegistryDatabase(_open('spenticals_registry'));

Future<void> deleteProfileDatabase(String profileId) async {
  final probe = await WasmDatabase.probe(sqlite3Uri: _sqlite, driftWorkerUri: _worker);
  for (final existing in probe.existingDatabases) {
    if (existing.$2 == _profileName(profileId)) await probe.deleteDatabase(existing);
  }
}
