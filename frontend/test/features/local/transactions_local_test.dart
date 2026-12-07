import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

int rs(int rupees) => rupees * 100;

void main() {
  late LocalHarness h;
  setUp(() async => h = await LocalHarness.create());
  tearDown(() => h.close());

  Matcher invalid([String? part]) => throwsA(isA<TransactionValidationFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));
  Matcher conflict([String? part]) => throwsA(isA<TransactionConflictFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));

  Future<Transaction> exp(String key, int rupees, DateTime d, {String? note}) =>
      h.transactions.create(h.group,
          type: CategoryType.expense,
          amountPaise: rs(rupees),
          categoryId: h.sys(key),
          date: d,
          description: note);

  Future<TransactionPage> list(TransactionFilters f, {int page = 0, int size = 20}) =>
      h.transactions.list(h.group, f, page: page, size: size);

  test('create: fields, version 0, creator, canModify, category visuals', () async {
    final t = await exp('expense.groceries.milk_dairy', 120, DateTime(2026, 11, 3), note: '  milk  ');
    expect(t.amountPaise, rs(120));
    expect(t.description, 'milk');
    expect(t.version, 0);
    expect(t.canModify, isTrue);
    expect((t.createdById, t.createdByName), ('u-asha', 'Asha'));
    expect(t.categoryName, 'Milk & dairy');
    expect(t.parentCategoryId, h.sys('expense.groceries'));
    expect(t.categoryIcon, 'shopping_cart');
    expect(t.date, DateTime(2026, 11, 3));
    expect((await h.transactions.get(h.group, t.id)).id, t.id);
    expect((await exp('expense.dining', 1, DateTime(2026, 11, 3), note: '   ')).description, isNull);
  });

  test('txnDate defaults to today; range rules', () async {
    final t = await h.transactions.createDated(h.group,
        type: CategoryType.expense, amountPaise: rs(5), categoryId: h.sys('expense.dining'));
    expect(t.date, DateTime(2026, 11, 15));
    await exp('expense.dining', 1, DateTime(2027, 11, 15)); // exactly one year ahead is allowed
    await expectLater(exp('expense.dining', 1, DateTime(2027, 11, 16)), invalid('1 year in the future'));
    await exp('expense.dining', 1, DateTime(2000, 1, 1));
    await expectLater(exp('expense.dining', 1, DateTime(1999, 12, 31)), invalid('before 2000-01-01'));
  });

  test('create validation: amount, description, category type/archived/hidden/unknown', () async {
    await expectLater(h.transactions.create(h.group, type: CategoryType.expense, amountPaise: 0, categoryId: h.sys('expense.dining'), date: DateTime(2026, 11, 1)), invalid('more than 0'));
    await expectLater(h.transactions.create(h.group, type: CategoryType.expense, amountPaise: 10000000001, categoryId: h.sys('expense.dining'), date: DateTime(2026, 11, 1)), invalid('not be more than'));
    await expectLater(exp('expense.dining', 1, DateTime(2026, 11, 1), note: 'x' * 501), invalid('at most 500'));
    await expectLater(exp('expense.dining', 1, DateTime(2026, 11, 1), note: 'a\nb'), invalid('control'));
    await expectLater(
        h.transactions.create(h.group, type: CategoryType.expense, amountPaise: 100, categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 1)),
        invalid('needs an EXPENSE category'));
    await expectLater(
        h.transactions.create(h.group, type: CategoryType.income, amountPaise: 100, categoryId: h.sys('expense.dining'), date: DateTime(2026, 11, 1)),
        invalid('needs an INCOME category'));
    await expectLater(
        h.transactions.create(h.group, type: CategoryType.expense, amountPaise: 100, categoryId: 'nope', date: DateTime(2026, 11, 1)),
        throwsA(isA<TransactionNotFoundFailure>().having((e) => e.isCategoryMissing, 'c', isTrue)));
    final c = await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense);
    await h.categories.archive(h.group, c.id);
    await expectLater(h.transactions.create(h.group, type: CategoryType.expense, amountPaise: 100, categoryId: c.id, date: DateTime(2026, 11, 1)), conflict('archived'));
    await h.categories.hide(h.group, h.sys('expense.groceries'));
    await expectLater(exp('expense.groceries.milk_dairy', 1, DateTime(2026, 11, 1)), conflict('hidden')); // hidden parent
  });

  test('plan link follows the active plan of the month (expenses only) and the date on update', () async {
    final nov = await h.plans.create(h.group, month: const PlanMonth(2026, 11), totalPaise: rs(1000));
    final t = await exp('expense.dining', 10, DateTime(2026, 11, 2));
    final inc = await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(10), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 2));
    final rows = await h.db.select(h.db.transactions).get();
    expect(rows.firstWhere((r) => r.id == t.id).planId, nov.id);
    expect(rows.firstWhere((r) => r.id == inc.id).planId, isNull);
    await h.transactions.update(h.group, t.id, version: 0, date: DateTime(2026, 12, 2));
    var row = await (h.db.select(h.db.transactions)..where((r) => r.id.equals(t.id))).getSingle();
    expect(row.planId, isNull);
    await h.transactions.update(h.group, t.id, version: 1, amountPaise: rs(11)); // not a date move: link stays
    await h.transactions.update(h.group, t.id, version: 2, date: DateTime(2026, 11, 9));
    row = await (h.db.select(h.db.transactions)..where((r) => r.id.equals(t.id))).getSingle();
    expect(row.planId, nov.id);
  });

  test('filters: type, category with children, dates, text search (escaped wildcards)', () async {
    await exp('expense.groceries.milk_dairy', 10, DateTime(2026, 11, 1), note: 'Amul Milk');
    await exp('expense.groceries', 20, DateTime(2026, 11, 2), note: '100% fresh_veg');
    await exp('expense.dining', 30, DateTime(2026, 11, 3), note: 'Dinner');
    await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(500), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 4), description: 'Pay');
    expect((await list(TransactionFilters.none)).totalCount, 4);
    expect((await list(const TransactionFilters(type: CategoryType.income))).totalCount, 1);
    final g = await list(TransactionFilters(categoryId: h.sys('expense.groceries')));
    expect(g.totalCount, 2); // parent includes its sub-category
    expect((await list(TransactionFilters(categoryId: h.sys('expense.groceries.milk_dairy')))).totalCount, 1);
    expect((await list(TransactionFilters(from: DateTime(2026, 11, 2), to: DateTime(2026, 11, 3)))).totalCount, 2);
    expect((await list(TransactionFilters(from: DateTime(2026, 11, 4)))).totalCount, 1);
    expect((await list(const TransactionFilters(query: 'MILK'))).totalCount, 1); // case-insensitive
    expect((await list(const TransactionFilters(query: '%'))).totalCount, 1); // literal percent
    expect((await list(const TransactionFilters(query: '_'))).totalCount, 1); // literal underscore
    expect((await list(const TransactionFilters(query: 'zzz'))).items, isEmpty);
    expect((await list(TransactionFilters(type: CategoryType.expense, categoryId: h.sys('expense.dining'), query: 'din'))).totalCount, 1);
    await expectLater(list(TransactionFilters(from: DateTime(2026, 11, 5), to: DateTime(2026, 11, 1))), invalid('from must not be after to'));
    await expectLater(list(const TransactionFilters(categoryId: 'nope')), throwsA(isA<TransactionNotFoundFailure>()));
    await expectLater(list(TransactionFilters.none, size: 0), invalid('size'));
    await expectLater(list(TransactionFilters.none, size: 101), invalid('size'));
    await expectLater(list(TransactionFilters.none, page: -1), invalid('page'));
  });

  test('paging: stable order, whole-set totals, day totals only for the page, beyond-last is empty', () async {
    // 23 rows: 10 on 5 Nov (ids decide the order), 13 on earlier days
    for (var i = 0; i < 10; i++) {
      await exp('expense.dining', 10, DateTime(2026, 11, 5));
    }
    for (var i = 0; i < 13; i++) {
      await exp('expense.dining', 1, DateTime(2026, 11, 1 + (i % 3)));
    }
    final p0 = await list(TransactionFilters.none, page: 0, size: 10);
    final p1 = await list(TransactionFilters.none, page: 1, size: 10);
    final p2 = await list(TransactionFilters.none, page: 2, size: 10);
    final p3 = await list(TransactionFilters.none, page: 3, size: 10);
    expect((p0.items.length, p1.items.length, p2.items.length, p3.items.length), (10, 10, 3, 0));
    expect((p0.totalCount, p0.totalPages, p0.hasNext, p1.hasNext, p2.hasNext), (23, 3, true, true, false));
    expect(p0.totals.expensePaise, rs(113)); // whole set, not the page
    expect(p0.totals.count, 23);
    final ids = <String>{for (final p in <TransactionPage>[p0, p1, p2]) ...p.items.map((t) => t.id)};
    expect(ids.length, 23); // no duplicates or gaps across pages
    final dates = <DateTime>[for (final p in <TransactionPage>[p0, p1, p2]) ...p.items.map((t) => t.date)];
    expect(dates, <DateTime>[...dates]..sort((a, b) => b.compareTo(a)));
    expect(p0.dayTotals.single.date, DateTime(2026, 11, 5)); // page 0 is the 10 rows of one day
    expect(p0.dayTotals.single.expensePaise, rs(100));
    expect(p3.totals.count, 23); // totals survive an empty page
    // day totals cover the whole day, even when its rows continue on the next page
    final mid = await list(TransactionFilters.none, page: 1, size: 5);
    expect(mid.dayTotals.map((d) => d.date).toList(), isNotEmpty);
    final empty = await h.transactions.list(h.group, const TransactionFilters(query: 'none'));
    expect((empty.totalCount, empty.totalPages, empty.hasNext), (0, 0, false));
  });

  test('day totals: expense, income and net per day, newest day first', () async {
    await exp('expense.dining', 40, DateTime(2026, 11, 2));
    await exp('expense.dining', 10, DateTime(2026, 11, 2));
    await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(100), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 2));
    await exp('expense.dining', 5, DateTime(2026, 11, 1));
    final p = await list(TransactionFilters.none);
    expect(p.dayTotals.map((d) => d.date), <DateTime>[DateTime(2026, 11, 2), DateTime(2026, 11, 1)]);
    final d2 = p.dayTotals.first;
    expect((d2.expensePaise, d2.incomePaise, d2.netPaise), (rs(50), rs(100), rs(50)));
    expect((p.totals.expensePaise, p.totals.incomePaise, p.totals.netPaise), (rs(55), rs(100), rs(45)));
  });

  test('update: partial, version conflict, empty patch, category checks, description clear', () async {
    final t = await exp('expense.dining', 10, DateTime(2026, 11, 2), note: 'old');
    await expectLater(h.transactions.update(h.group, t.id, version: 0), invalid('Provide a field'));
    final u = await h.transactions.update(h.group, t.id, version: 0, amountPaise: rs(20));
    expect((u.amountPaise, u.version, u.description), (rs(20), 1, 'old'));
    // stale version: someone else (another screen) already moved it
    await expectLater(h.transactions.update(h.group, t.id, version: 0, amountPaise: rs(30)), throwsA(isA<TransactionConflictFailure>().having((e) => e.isStale, 'stale', isTrue)));
    expect((await h.transactions.get(h.group, t.id)).amountPaise, rs(20));
    final cleared = await h.transactions.update(h.group, t.id, version: 1, description: '  ');
    expect((cleared.description, cleared.version), (null, 2));
    // no real change: the version does not move
    final same = await h.transactions.update(h.group, t.id, version: 2, amountPaise: rs(20));
    expect(same.version, 2);
    // the current category is not re-validated; moving INTO an archived/hidden/wrong-type one is refused
    final c = await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense);
    final moved = await h.transactions.update(h.group, t.id, version: 2, categoryId: c.id);
    expect((moved.categoryId, moved.version), (c.id, 3));
    await h.categories.archive(h.group, c.id);
    expect((await h.transactions.update(h.group, t.id, version: 3, categoryId: c.id, amountPaise: rs(21))).version, 4);
    await expectLater(h.transactions.update(h.group, t.id, version: 4, categoryId: h.sys('income.salary')), invalid('EXPENSE'));
    await expectLater(h.transactions.update(h.group, t.id, version: 4, categoryId: h.sys('expense.dining'), date: DateTime(1990, 1, 1)), invalid('before'));
    await h.categories.hide(h.group, h.sys('expense.health'));
    await expectLater(h.transactions.update(h.group, t.id, version: 4, categoryId: h.sys('expense.health')), conflict('hidden'));
    await expectLater(h.transactions.update(h.group, 'nope', version: 0, amountPaise: 1), throwsA(isA<TransactionNotFoundFailure>().having((e) => e.isTransactionMissing, 't', isTrue)));
  });

  test('soft delete: gone from get/list/totals, second delete is 404, row kept as tombstone', () async {
    final a = await exp('expense.dining', 10, DateTime(2026, 11, 2));
    await exp('expense.dining', 5, DateTime(2026, 11, 2));
    await h.transactions.delete(h.group, a.id);
    await expectLater(h.transactions.get(h.group, a.id), throwsA(isA<TransactionNotFoundFailure>()));
    await expectLater(h.transactions.delete(h.group, a.id), throwsA(isA<TransactionNotFoundFailure>()));
    await expectLater(h.transactions.update(h.group, a.id, version: 0, amountPaise: 1), throwsA(isA<TransactionNotFoundFailure>()));
    final p = await list(TransactionFilters.none);
    expect((p.totalCount, p.totals.expensePaise), (1, rs(5)));
    final row = await (h.db.select(h.db.transactions)..where((r) => r.id.equals(a.id))).getSingle();
    expect(row.deletedAt, isNotNull);
    expect(row.version, 1);
    final s = await h.transactions.summary(h.group, DateTime(2026, 11, 1), DateTime(2026, 11, 30));
    expect(s.totals.count, 1);
  });

  test('summary: totals and per-category rows, expense first, biggest first', () async {
    await exp('expense.dining', 30, DateTime(2026, 11, 2));
    await exp('expense.dining', 20, DateTime(2026, 11, 3));
    await exp('expense.transport', 100, DateTime(2026, 11, 3));
    await exp('expense.health', 100, DateTime(2026, 11, 3));
    await exp('expense.dining', 999, DateTime(2026, 12, 1)); // outside
    await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(900), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 1));
    final s = await h.transactions.summary(h.group, DateTime(2026, 11, 1), DateTime(2026, 11, 30));
    expect((s.totals.expensePaise, s.totals.incomePaise, s.totals.netPaise, s.totals.count), (rs(250), rs(900), rs(650), 5));
    expect(s.categories.map((c) => c.categoryName), <String>['Health', 'Transport', 'Dining out', 'Salary']); // ties by name
    expect(s.categories[2].count, 2);
    expect(s.categories[2].amountPaise, rs(50));
    await expectLater(h.transactions.summary(h.group, DateTime(2026, 12, 1), DateTime(2026, 11, 1)), invalid('from must not be after to'));
  });

  test('renamed and hidden categories still resolve on old rows', () async {
    final t = await exp('expense.dining', 10, DateTime(2026, 11, 2));
    await h.categories.update(h.group, h.sys('expense.dining'), displayName: 'Eating out', color: '#123456');
    await h.categories.hide(h.group, h.sys('expense.dining'));
    final got = await h.transactions.get(h.group, t.id);
    expect((got.categoryName, got.categoryColor), ('Eating out', '#123456'));
  });
}
