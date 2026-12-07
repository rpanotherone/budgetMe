
import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/profile_registry.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

// Low cost so the suite stays fast; production uses PinHasher.defaultIterations.
const PinHasher fast = PinHasher(iterations: 1000);

void main() {
  group('PIN hashing', () {
    test('hash is salted, self describing and never contains the PIN', () async {
      final a = await fast.hash('2580');
      final b = await fast.hash('2580');
      expect(a, isNot(b)); // fresh random salt each time
      expect(a, startsWith(r'pbkdf2-sha256$1000$'));
      expect(a.contains('2580'), isFalse);
      expect(a.split(r'$').length, 4);
    });

    test('verify: right PIN, wrong PIN, near misses', () async {
      final h = await fast.hash('2580');
      expect(await fast.verify('2580', h), isTrue);
      expect(await fast.verify('2581', h), isFalse);
      expect(await fast.verify('', h), isFalse);
      expect(await fast.verify('2580 ', h), isFalse);
      expect(await fast.verify('25800', h), isFalse);
    });

    test('verify uses the stored cost, so raising the default later still accepts old hashes', () async {
      final old = await const PinHasher(iterations: 500).hash('pass word 1');
      expect(await const PinHasher(iterations: 2000).verify('pass word 1', old), isTrue);
    });

    test('malformed or foreign stored values are rejected, never thrown', () async {
      for (final bad in <String>['', 'plain', r'md5$1$a$b', r'pbkdf2-sha256$x$a$b', r'pbkdf2-sha256$0$AAAA$AAAA', r'pbkdf2-sha256$10$!!$??']) {
        expect(await fast.verify('2580', bad), isFalse, reason: bad);
      }
    });


    test('policy: length bounds', () {
      expect(PinHasher.validate('123'), isNotNull);
      expect(PinHasher.validate('1234'), isNull);
      expect(PinHasher.validate('x' * 65), isNotNull);
    });
  });

  group('profile registry', () {
    late RegistryDatabase reg;
    late ProfileRegistry profiles;
    setUp(() {
      reg = RegistryDatabase(NativeDatabase.memory());
      profiles = ProfileRegistry(reg, hasher: fast, clock: fixedNow);
    });
    tearDown(() => reg.close());

    test('create, list, verify, change PIN; the PIN is never stored', () async {
      final asha = await profiles.create(displayName: ' Asha ', pin: '2580', avatar: 'a1');
      final ben = await profiles.create(displayName: 'Ben', pin: 'bens-secret');
      expect((await profiles.list()).map((p) => p.displayName), <String>['Asha', 'Ben']);
      expect(asha.avatar, 'a1');
      expect(asha.identity.userId, asha.id);
      expect(await profiles.verifyPin(asha.id, '2580'), isTrue);
      expect(await profiles.verifyPin(asha.id, 'bens-secret'), isFalse); // PINs are per profile
      expect(await profiles.verifyPin(ben.id, 'bens-secret'), isTrue);
      expect(await profiles.verifyPin('missing', '2580'), isFalse);
      expect(await profiles.storedHash(asha.id), isNot(contains('2580')));
      await expectLater(profiles.changePin(asha.id, 'wrong', '9999'), throwsA(isA<ProfileException>()));
      await profiles.changePin(asha.id, '2580', '9999');
      expect(await profiles.verifyPin(asha.id, '2580'), isFalse);
      expect(await profiles.verifyPin(asha.id, '9999'), isTrue);
    });

    test('names must be unique (case-insensitive) and valid; short PIN refused', () async {
      await profiles.create(displayName: 'Asha', pin: '2580');
      await expectLater(profiles.create(displayName: 'asha', pin: '2580'), throwsA(isA<ProfileException>()));
      await expectLater(profiles.create(displayName: '  ', pin: '2580'), throwsA(isA<ProfileException>()));
      await expectLater(profiles.create(displayName: 'Ben', pin: '12'), throwsA(isA<ProfileException>()));
      await profiles.remove((await profiles.list()).single.id);
      expect(await profiles.list(), isEmpty);
    });
  });

  group('profile isolation', () {
    test('two profile databases share no rows, groups, ids or change logs', () async {
      final a = await LocalHarness.create(me: const LocalIdentity(userId: 'a', userName: 'Asha'));
      final b = await LocalHarness.create(me: const LocalIdentity(userId: 'b', userName: 'Ben'));
      expect(a.group, isNot(b.group));

      final pets = await a.categories.create(a.group, name: 'Pets', type: CategoryType.expense);
      await a.categories.hide(a.group, a.sys('expense.groceries'));
      await a.transactions.create(a.group,
          type: CategoryType.expense, amountPaise: 12300, categoryId: pets.id, date: DateTime(2026, 11, 3), description: 'secret');
      final plan = await a.plans.create(a.group, month: const PlanMonth(2026, 11), totalPaise: 100000);
      await a.plans.upsertAllocation(a.group, plan.id, pets.id, amountPaise: 5000);

      // B sees none of it: default tree only, no hidden flag, no rows
      final bTree = await b.categories.list(b.group);
      expect(bTree.find(pets.id), isNull);
      expect(bTree.find(a.sys('expense.groceries')), isNotNull);
      expect((await b.transactions.list(b.group, TransactionFilters.none)).totalCount, 0);
      expect(await b.plans.list(b.group, includeArchived: true), isEmpty);
      expect((await b.dashboard.load(b.group)).recent, isEmpty);
      expect((await b.db.select(b.db.changeLog).get()), isEmpty);

      // B cannot address A's data, even with A's ids and A's group id
      await expectLater(b.categories.list(a.group), throwsA(isA<Object>()));
      await expectLater(b.transactions.list(a.group, TransactionFilters.none), throwsA(isA<Object>()));
      await expectLater(b.plans.get(b.group, plan.id), throwsA(isA<Object>()));
      await expectLater(b.categories.hide(b.group, pets.id), throwsA(isA<Object>()));

      // and the raw tables are disjoint
      expect((await b.db.select(b.db.transactions).get()), isEmpty);
      expect((await b.db.select(b.db.budgetAllocations).get()), isEmpty);
      expect((await a.db.select(a.db.transactions).get()).single.description, 'secret');

      // system category ids are the same on every device (needed by sync), custom ids are not shared
      expect(a.sys('expense.dining'), b.sys('expense.dining'));
      await a.close();
      await b.close();
    });

    test('the repositories follow the active session of the provider switch', () async {
      final a = await LocalHarness.create();
      final b = await LocalHarness.create();
      final container = ProviderContainer(overrides: [
        dataSourceProvider.overrideWithValue(DataSource.local),
      ]);
      addTearDown(container.dispose);
      // no session yet: using the local source fails loudly instead of touching another profile
      expect(() => container.read(categoriesRepositoryProvider), throwsA(isA<StateError>()));

      container.read(activeLocalSessionProvider.notifier).activate(a.session);
      final repoA = container.read(categoriesRepositoryProvider);
      expect(repoA, isA<Object>());
      final pets = await repoA.create(a.group, name: 'Pets', type: CategoryType.expense);
      expect((await repoA.list(a.group)).find(pets.id), isNotNull);
      expect(container.read(plansRepositoryProvider), isNotNull);
      expect(container.read(transactionsRepositoryProvider), isNotNull);
      expect(container.read(dashboardRepositoryProvider), isNotNull);

      container.read(activeLocalSessionProvider.notifier).activate(b.session);
      final repoB = container.read(categoriesRepositoryProvider);
      expect((await repoB.list(b.group)).find(pets.id), isNull); // switched profile: other database
      await b.close();
      await a.close();
    });

    test('DATA_SOURCE parsing: local only on an explicit value, remote by default', () {
      expect(DataSource.parse('local'), DataSource.local);
      expect(DataSource.parse(' LOCAL '), DataSource.local);
      expect(DataSource.parse('remote'), DataSource.remote);
      expect(DataSource.parse(''), DataSource.remote);
      expect(DataSource.parse('memory'), DataSource.remote);
      expect(ProviderContainer().read(dataSourceProvider), DataSource.remote);
    });
  });
}

