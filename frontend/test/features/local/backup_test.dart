import 'dart:io';

import 'package:spenticals/core/local/backup/backup_models.dart';
import 'package:spenticals/core/local/backup/backup_service.dart';
import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/core/local/db/seed_categories.dart';
import 'package:spenticals/core/local/local_profile_providers.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/local_categories_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sql;

const PinHasher fast = PinHasher(iterations: 1000);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory root;
  late BackupService service;

  Future<File> profileFile(String id) async {
    final dir = Directory(p.join(root.path, 'profiles', id))..createSync(recursive: true);
    return File(p.join(dir.path, 'data.sqlite'));
  }

  Future<AppDatabase> open(String id) async => AppDatabase(
        NativeDatabase(await profileFile(id)),
        clock: () => DateTime(2026, 11, 15, 10),
        seed: SeedProfile.full,
      );

  Future<void> addExpense(AppDatabase db, LocalIdentity me, int rupees, String note) async {
    final repo = LocalTransactionsRepository(db, me);
    await repo.create(
      await db.groupId(),
      type: CategoryType.expense,
      amountPaise: rupees * 100,
      categoryId: systemCategoryId('expense.dining'),
      date: DateTime(2026, 11, 10),
      description: note,
    );
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('spenticals_backup_');
    service = BackupService(profileFile: profileFile);
  });
  tearDown(() => root.deleteSync(recursive: true));

  const asha = LocalIdentity(userId: 'asha', userName: 'Asha');

  test('backup then restore into another profile keeps the data and the group id', () async {
    final src = await open('asha');
    await addExpense(src, asha, 250, 'lunch');
    await addExpense(src, asha, 90, 'tea');
    await LocalCategoriesRepository(src)
        .create(await src.groupId(), name: 'Pets', type: CategoryType.expense);
    final groupId = await src.groupId();

    final out = Directory(p.join(root.path, 'out'))..createSync();
    final backup = await service.createBackup(src, 'Asha K.', now: DateTime(2026, 12, 3), directory: out);
    expect(backup.fileName, 'spenticals-backup-Asha-K-2026-12-03.sqlite');
    await src.close();

    final info = await service.inspect(backup.path);
    expect(info.transactions, 2);
    expect(info.customCategories, 1);

    // Restore into a different (empty) profile, as on a new phone.
    final fresh = await open('ravi');
    await fresh.groupId();
    await fresh.close();
    await service.replaceProfileFile('ravi', backup.path);
    final restored = await open('ravi');
    expect(await restored.groupId(), groupId);
    final page = await LocalTransactionsRepository(restored, asha)
        .list(groupId, TransactionFilters.none);
    expect(page.items.map((t) => t.description), unorderedEquals(<String?>['lunch', 'tea']));
    await restored.close();
  });

  test('restore keeps the previous data as before-restore and drops stale WAL files', () async {
    final src = await open('asha');
    await addExpense(src, asha, 100, 'old');
    await src.close();
    final other = await open('other');
    await addExpense(other, asha, 5, 'new');
    final out = Directory(p.join(root.path, 'out'))..createSync();
    final backup = await service.createBackup(other, 'Other', directory: out);
    await other.close();

    final target = await profileFile('asha');
    await File('${target.path}-wal').writeAsString('stale');
    await service.replaceProfileFile('asha', backup.path);

    expect(File('${target.path}.before-restore').existsSync(), isTrue);
    expect(File('${target.path}-wal').existsSync(), isFalse);
    final now = await open('asha');
    final page = await LocalTransactionsRepository(now, asha)
        .list(await now.groupId(), TransactionFilters.none);
    expect(page.items.single.description, 'new');
    await now.close();
    // The safety copy still has the old row.
    final old = sql.sqlite3.open('${target.path}.before-restore', mode: sql.OpenMode.readOnly);
    expect(old.select("SELECT description FROM transactions").single['description'], 'old');
    old.close();
  });

  group('rejects files that are not usable backups', () {
    Future<void> expectRejected(String path, String part) => expectLater(
        service.inspect(path),
        throwsA(isA<BackupException>().having((e) => e.message, 'message', contains(part))));

    test('missing file', () => expectRejected(p.join(root.path, 'nope.sqlite'), 'could not be found'));

    test('plain text', () async {
      final f = File(p.join(root.path, 'x.sqlite'))..writeAsStringSync('hello, not a database');
      await expectRejected(f.path, 'not a Spenticals backup');
    });

    test('another SQLite database', () async {
      final f = File(p.join(root.path, 'other.sqlite'));
      final db = sql.sqlite3.open(f.path)..execute('CREATE TABLE t (a INT)');
      db.close();
      await expectRejected(f.path, 'not a Spenticals backup');
    });

    test('a backup from a newer app version', () async {
      final src = await open('asha');
      await src.groupId();
      final out = Directory(p.join(root.path, 'out'))..createSync();
      final b = await service.createBackup(src, 'A', directory: out);
      await src.close();
      final db = sql.sqlite3.open(b.path)..execute('PRAGMA user_version = 99');
      db.close();
      await expectRejected(b.path, 'newer version');
    });

    test('replaceProfileFile refuses a bad file and leaves the profile untouched', () async {
      final src = await open('asha');
      await addExpense(src, asha, 10, 'keep');
      await src.close();
      final bad = File(p.join(root.path, 'bad.sqlite'))..writeAsStringSync('junk');
      await expectLater(service.replaceProfileFile('asha', bad.path), throwsA(isA<BackupException>()));
      final again = await open('asha');
      final page = await LocalTransactionsRepository(again, asha)
          .list(await again.groupId(), TransactionFilters.none);
      expect(page.items.single.description, 'keep');
      await again.close();
    });
  });

  group('profile management through the controller', () {
    late RegistryDatabase reg;
    late ProviderContainer container;
    late LocalProfile profile;
    late DateTime now;

    setUp(() async {
      reg = RegistryDatabase(NativeDatabase.memory());
      now = DateTime(2026, 11, 15, 10);
      container = ProviderContainer(overrides: <Override>[
        dataSourceProvider.overrideWithValue(DataSource.local),
        profileRegistryProvider.overrideWith((ref) async => ProfileRegistry(reg, hasher: fast)),
        localAuthControllerProvider.overrideWith((ref) => LocalAuthController(
              ref,
              clock: () => now,
              openDatabase: open,
              backup: service,
              deleteFiles: (id) async => (await profileFile(id)).parent.deleteSync(recursive: true),
            )),
      ]);
      profile = await (await container.read(profileRegistryProvider.future))
          .create(displayName: 'Asha', pin: '2580');
      await container.read(localAuthControllerProvider).unlock(profile, '2580');
    });

    tearDown(() async {
      await container.read(activeLocalSessionProvider.notifier).deactivate();
      container.dispose();
      await reg.close();
    });

    LocalAuthController auth() => container.read(localAuthControllerProvider);
    AppDatabase db() => container.read(activeLocalSessionProvider)!.database;

    test('change PIN: wrong old PIN refused, new PIN works afterwards', () async {
      await expectLater(auth().changePin('0000', '1357'), throwsA(isA<ProfileException>()));
      await auth().changePin('2580', '1357');
      final registry = await container.read(profileRegistryProvider.future);
      expect(await registry.verifyPin(profile.id, '1357'), isTrue);
      expect(await registry.verifyPin(profile.id, '2580'), isFalse);
    });

    test('backup and restore through the controller swaps the database', () async {
      await addExpense(db(), profile.identity, 40, 'before');
      final out = Directory(p.join(root.path, 'out'))..createSync();
      final file = await service.createBackup(db(), 'Asha', directory: out);
      await addExpense(db(), profile.identity, 60, 'after');

      await expectLater(auth().restoreBackup(file.path, '9999'), throwsA(isA<ProfileException>()));
      await auth().restoreBackup(file.path, '2580');

      final page = await LocalTransactionsRepository(db(), profile.identity)
          .list(await db().groupId(), TransactionFilters.none);
      expect(page.items.map((t) => t.description), <String?>['before']);
    });

    test('delete profile needs the PIN, signs out and removes the files', () async {
      final dir = (await profileFile(profile.id)).parent;
      await expectLater(auth().deleteProfile('9999'), throwsA(isA<ProfileException>()));
      expect(container.read(activeLocalSessionProvider), isNotNull);
      expect(dir.existsSync(), isTrue);

      await auth().deleteProfile('2580');
      expect(container.read(activeLocalSessionProvider), isNull);
      expect((await (await container.read(profileRegistryProvider.future)).list()), isEmpty);
      expect(dir.existsSync(), isFalse);
    });
  });
}
