import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/categories/data/mock_categories_repository.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/transactions/data/mock_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

MockTransactionsRepository _repo(MockCategoriesRepository cats) =>
    MockTransactionsRepository(categories: cats)..today = DateTime(2026, 3, 15);

Future<Transaction> _add(MockTransactionsRepository r,
        {String group = 'g-personal',
        int paise = 1000,
        String cat = 'sys-dining',
        CategoryType type = CategoryType.expense,
        DateTime? date}) =>
    r.create(group,
        type: type,
        amountPaise: paise,
        categoryId: cat,
        date: date ?? DateTime(2026, 3, 10));

void main() {
  group('mock repository follows the server rules', () {
    test('create rules: amount, date, type, hidden, archived', () async {
      final cats = MockCategoriesRepository();
      final r = _repo(cats);
      expect(_add(r, paise: 0),
          throwsA(isA<TransactionValidationFailure>()));
      expect(_add(r, paise: 100000000 * 100 + 1),
          throwsA(isA<TransactionValidationFailure>()));
      expect(_add(r, date: DateTime(1999, 12, 31)),
          throwsA(isA<TransactionValidationFailure>()));
      expect(_add(r, date: DateTime(2027, 3, 16)),
          throwsA(isA<TransactionValidationFailure>()));
      expect(_add(r, cat: 'sys-salary'),
          throwsA(isA<TransactionValidationFailure>())); // income category
      expect(_add(r, cat: 'nope'), throwsA(isA<TransactionNotFoundFailure>()));
      await cats.hide('g-personal', 'sys-groceries');
      expect(_add(r, cat: 'sys-groceries'),
          throwsA(isA<TransactionConflictFailure>()));
      final ok = await _add(r, paise: 100000000 * 100);
      expect(ok.amountPaise, 10000000000);
    });

    test('roles: VIEWER reads only, EDITOR own rows only, ADMIN any', () async {
      final r = _repo(MockCategoriesRepository());
      expect(_add(r, group: 'g-flat'),
          throwsA(isA<TransactionForbiddenFailure>()));
      final own = await _add(r, group: 'g-business', cat: 'sys-transport');
      final other = r.seed('g-business',
          type: CategoryType.expense,
          amountPaise: 500,
          categoryId: 'sys-transport',
          date: DateTime(2026, 3, 1),
          createdById: '2');
      expect(own.canModify, isTrue);
      expect(other.canModify, isFalse);
      expect(r.delete('g-business', other.id),
          throwsA(isA<TransactionForbiddenFailure>()));
      await r.delete('g-business', own.id);
      expect(r.delete('g-business', own.id),
          throwsA(isA<TransactionNotFoundFailure>())); // second delete
      expect(r.list('g-unknown', TransactionFilters.none),
          throwsA(isA<TransactionNotFoundFailure>()));
    });

    test('version: stale update is a 409, a good one bumps it', () async {
      final r = _repo(MockCategoriesRepository());
      final t = await _add(r);
      final v1 = await r.update('g-personal', t.id, version: 0, amountPaise: 2000);
      expect(v1.version, 1);
      expect(v1.amountPaise, 2000);
      expect(
          r.update('g-personal', t.id, version: 0, amountPaise: 3000),
          throwsA(isA<TransactionConflictFailure>()
              .having((e) => e.isStale, 'isStale', isTrue)));
      expect(r.update('g-personal', t.id, version: 1),
          throwsA(isA<TransactionValidationFailure>())); // empty patch
    });

    test('list: sort, parent roll-up, paging, whole-set totals, day totals',
        () async {
      final r = _repo(MockCategoriesRepository());
      await _add(r, paise: 100, cat: 'sys-groceries');
      await _add(r, paise: 200, cat: 'sys-veg'); // child of groceries
      await _add(r, paise: 400, cat: 'sys-dining', date: DateTime(2026, 3, 11));
      await _add(r,
          paise: 5000,
          cat: 'sys-salary',
          type: CategoryType.income,
          date: DateTime(2026, 3, 11));
      final all = await r.list('g-personal', TransactionFilters.none, size: 2);
      expect(all.items.map((t) => t.date).toList(),
          <DateTime>[DateTime(2026, 3, 11), DateTime(2026, 3, 11)]);
      expect(all.hasNext, isTrue);
      expect(all.totalCount, 4);
      expect(all.totals.expensePaise, 700);
      expect(all.totals.incomePaise, 5000);
      expect(all.totals.netPaise, 4300);
      expect(all.dayTotals.single.netPaise, 4600);
      final parent = await r.list(
          'g-personal', const TransactionFilters(categoryId: 'sys-groceries'));
      expect(parent.items, hasLength(2)); // parent includes its child
      final child = await r.list(
          'g-personal', const TransactionFilters(categoryId: 'sys-veg'));
      expect(child.items, hasLength(1));
      final beyond =
          await r.list('g-personal', TransactionFilters.none, page: 9);
      expect(beyond.items, isEmpty);
      expect(beyond.totals.count, 4);
    });
  });

  group('ActivityListNotifier', () {
    test('loadMore appends, merges day totals, ends, and ignores repeats',
        () async {
      final cats = MockCategoriesRepository();
      final r = _repo(cats);
      for (var i = 0; i < 25; i++) {
        await _add(r, paise: 100 + i);
      }
      final c = ProviderContainer(overrides: [
        transactionsRepositoryProvider.overrideWithValue(r),
      ]);
      addTearDown(c.dispose);
      const q = TransactionsQuery('g-personal', TransactionFilters.none);
      final sub = c.listen(activityListProvider(q), (_, __) {});
      addTearDown(sub.close);
      var s = await c.read(activityListProvider(q).future);
      expect(s.items, hasLength(20));
      expect(s.hasNext, isTrue);
      final n = c.read(activityListProvider(q).notifier);
      await n.loadMore();
      s = c.read(activityListProvider(q)).requireValue;
      expect(s.items, hasLength(25));
      expect(s.hasNext, isFalse);
      expect(s.items.map((t) => t.id).toSet(), hasLength(25));
      expect(s.totals.count, 25);
      await n.loadMore(); // at the end: no further call
      expect(r.calls.where((c) => c.startsWith('list:')).length, 2);
    });

    test('a failed loadMore keeps the rows and reports the message',
        () async {
      final r = _repo(MockCategoriesRepository());
      for (var i = 0; i < 25; i++) {
        await _add(r);
      }
      final c = ProviderContainer(overrides: [
        transactionsRepositoryProvider.overrideWithValue(r),
      ]);
      addTearDown(c.dispose);
      const q = TransactionsQuery('g-personal', TransactionFilters.none);
      final sub = c.listen(activityListProvider(q), (_, __) {});
      addTearDown(sub.close);
      await c.read(activityListProvider(q).future);
      r.failNext = const TransactionUnavailableFailure('Offline.');
      await c.read(activityListProvider(q).notifier).loadMore();
      final s = c.read(activityListProvider(q)).requireValue;
      expect(s.items, hasLength(20));
      expect(s.loadMoreError, 'Offline.');
      expect(s.loadingMore, isFalse);
      await c.read(activityListProvider(q).notifier).loadMore();
      expect(c.read(activityListProvider(q)).requireValue.items, hasLength(25));
      expect(
          c.read(activityListProvider(q)).requireValue.loadMoreError, isNull);
    });

    test('filters notifier sets and clears', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(activityFiltersProvider.notifier)
          .set(const TransactionFilters(query: 'x'));
      expect(c.read(activityFiltersProvider).query, 'x');
      c.read(activityFiltersProvider.notifier).clear();
      expect(c.read(activityFiltersProvider).isActive, isFalse);
    });
  });
}
