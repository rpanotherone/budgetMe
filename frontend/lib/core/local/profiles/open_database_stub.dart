import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';

/// Web build: there is no on-device SQLite. The app keeps using the HTTP repositories (DATA_SOURCE=remote).
Future<AppDatabase> openProfileDatabase(String profileId, {DateTime Function()? clock}) =>
    throw UnsupportedError('The local database is not available on this platform');

Future<RegistryDatabase> openRegistryDatabase() =>
    throw UnsupportedError('The local database is not available on this platform');

Future<void> deleteProfileDatabase(String profileId) async {}
