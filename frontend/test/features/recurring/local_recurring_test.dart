import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/recurring/data/local_recurring_repository.dart';
import 'package:spenticals/features/recurring/data/recurrence.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';

import '../../support/local_db.dart';

void main() {
  late AppDatabase db;
  late LocalRecurringRepository repo;
  late LocalTransactionsRepository txns;
  late String gid;
  var now = DateTime(2026, 4, 30, 9);

  setUp(() async {
    now = DateTime(2026, 4, 30, 9);
    db = memoryDb(clock: () => now);
    txns = LocalTransactionsRepository(db, const LocalIdentity(userId: 'u-asha', userName: 'Asha'));
    repo = LocalRecurringRepository(db, txns);
    gid = await db.groupId();
  });
  tearDown(() => db.close());

  Future<String> expenseCategory() async {
    final cats = await db.select(db.categories).get();
    return cats.firstWhere((c) => c.type == 'EXPENSE' && c.parentId != null && c.deletedAt == null).id;
  }

  Future<List<Transaction>> all() async =>
      (await txns.list(gid, const TransactionFilters(), size: 100)).items;

  test('catches up every missed month once, then does nothing on the next run', () async {
    final cat = await expenseCategory();
    await repo.create(gid,
        type: CategoryType.expense,
        amountPaise: 150000,
        categoryId: cat,
        frequency: Frequency.monthly,
        startDate: DateTime(2026, 1, 31),
        description: 'Rent');
    final run = await repo.processDue(gid);
    expect(run.created, 4);
    expect((await all()).map((t) => '${t.date.month}-${t.date.day}').toList().reversed,
        ['1-31', '2-28', '3-31', '4-30']);
    expect((await repo.processDue(gid)).created, 0);
    expect((await all()).length, 4);

    now = DateTime(2026, 5, 31, 8);
    expect((await repo.processDue(gid)).created, 1);
  });

  test('deleting a rule keeps past entries and stops new ones', () async {
    final cat = await expenseCategory();
    final r = await repo.create(gid,
        type: CategoryType.expense,
        amountPaise: 1000,
        categoryId: cat,
        frequency: Frequency.daily,
        startDate: DateTime(2026, 4, 28));
    await repo.processDue(gid);
    expect((await all()).length, 3);
    await repo.delete(gid, r.id);
    now = DateTime(2026, 5, 5);
    expect((await repo.processDue(gid)).created, 0);
    expect((await all()).length, 3);
    expect(await repo.list(gid), isEmpty);
  });

  test('an unusable category skips the rule without losing others', () async {
    final cat = await expenseCategory();
    await repo.create(gid,
        type: CategoryType.expense, amountPaise: 500, categoryId: cat, frequency: Frequency.daily, startDate: DateTime(2026, 4, 29));
    await db.customStatement("UPDATE categories SET archived_at = 1 WHERE id = '$cat'");
    final run = await repo.processDue(gid);
    expect(run.created, 0);
    expect(run.skipped, 1);
  });

  test('rejects a wrong-type category, bad amount and end before start', () async {
    final cat = await expenseCategory();
    expect(
        () => repo.create(gid,
            type: CategoryType.income, amountPaise: 1, categoryId: cat, frequency: Frequency.daily, startDate: now),
        throwsA(isA<Object>()));
    expect(
        () => repo.create(gid,
            type: CategoryType.expense, amountPaise: 0, categoryId: cat, frequency: Frequency.daily, startDate: now),
        throwsA(isA<Object>()));
    expect(
        () => repo.create(gid,
            type: CategoryType.expense,
            amountPaise: 1,
            categoryId: cat,
            frequency: Frequency.daily,
            startDate: now,
            endDate: now.subtract(const Duration(days: 1))),
        throwsA(isA<Object>()));
  });
}
