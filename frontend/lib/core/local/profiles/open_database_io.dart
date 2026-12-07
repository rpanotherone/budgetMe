import 'dart:io';

import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<Directory> _root() async {
  final docs = await getApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'spenticals'));
  if (!await dir.exists()) await dir.create(recursive: true);
  return dir;
}

/// `<documents>/spenticals/profiles/<profileId>/data.sqlite`: one file per profile (isolation).
Future<File> profileDatabaseFile(String profileId) async {
  final dir = Directory(p.join((await _root()).path, 'profiles', profileId));
  if (!await dir.exists()) await dir.create(recursive: true);
  return File(p.join(dir.path, 'data.sqlite'));
}

Future<AppDatabase> openProfileDatabase(String profileId, {DateTime Function()? clock}) async =>
    AppDatabase(NativeDatabase.createInBackground(await profileDatabaseFile(profileId)),
        clock: clock);

Future<RegistryDatabase> openRegistryDatabase() async => RegistryDatabase(
    NativeDatabase.createInBackground(File(p.join((await _root()).path, 'registry.sqlite'))));

/// Deletes the profile's whole folder: database, write-ahead files and any `before-restore` copy (the caller closed
/// the database first).
Future<void> deleteProfileDatabase(String profileId) async {
  final dir = (await profileDatabaseFile(profileId)).parent;
  if (await dir.exists()) await dir.delete(recursive: true);
}
