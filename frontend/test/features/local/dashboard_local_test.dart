import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

const PlanMonth nov = PlanMonth(2026, 11);

int rs(int rupees) => rupees * 100;

void main() {
  late LocalHarness h;
  setUp(() async => h = await LocalHarness.create());
  tearDown(() => h.close());

  Future<void> exp(String key, int rupees, DateTime d, {String? note}) => h.transactions
      .create(h.group,
          type: CategoryType.expense,
          amountPaise: rs(rupees),
          categoryId: h.sys(key),
          date: d,
          description: note)
      .then((_) {});

  test('empty month: zeros, no budget, no alerts, month defaults to the clock', () async {
    final d = await h.dashboard.load(h.group);
    expect(d.month, nov);
    expect((d.totals.incomePaise, d.totals.expensePaise, d.totals.netPaise), (0, 0, 0));
    expect(d.budget, isNull);
    expect(d.topCategories, isEmpty);
    expect(d.recent, isEmpty);
    expect(d.alerts, isEmpty);
  });

  test('totals, net, budget, parent roll-up, allocated figures and exclusions', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(10000));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: rs(1000), thresholdPct: 75);
    await exp('expense.groceries.milk_dairy', 500, DateTime(2026, 11, 2));
    await exp('expense.groceries', 350, DateTime(2026, 11, 3));
    await exp('expense.dining', 200, DateTime(2026, 11, 4));
    await exp('expense.dining', 777, DateTime(2026, 10, 30)); // other month
    final gone = await h.transactions.create(h.group,
        type: CategoryType.expense, amountPaise: rs(5000), categoryId: h.sys('expense.travel'), date: DateTime(2026, 11, 5));
    await h.transactions.delete(h.group, gone.id);
    await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(5000), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 1));
    final d = await h.dashboard.load(h.group, month: nov);
    expect((d.totals.incomePaise, d.totals.expensePaise, d.totals.netPaise), (rs(5000), rs(1050), rs(3950)));
    expect(d.budget!.planId, p.id);
    expect((d.budget!.totalPaise, d.budget!.spentPaise, d.budget!.remainingPaise), (rs(10000), rs(1050), rs(8950)));
    expect(d.budget!.percentUsed, 10.5);
    expect(d.budget!.status, BudgetStatus.ok);
    expect(d.topCategories.map((c) => c.categoryName), <String>['Groceries', 'Dining out']);
    final g = d.topCategories.first;
    expect((g.spentPaise, g.allocatedPaise, g.percentUsed, g.alertThresholdPct, g.status), (rs(850), rs(1000), 85.0, 75, BudgetStatus.nearing));
    final dining = d.topCategories.last;
    expect((dining.allocatedPaise, dining.percentUsed, dining.status, dining.alertThresholdPct), (null, null, null, null));
    expect(dining.isBudgeted, isFalse);
    expect(d.alerts.single.categoryName, 'Groceries');
  });

  test('top categories: at most 5, biggest first, ties by id', () async {
    const keys = <String>[
      'expense.housing', 'expense.groceries', 'expense.dining', 'expense.transport', 'expense.utilities',
      'expense.health', 'expense.education',
    ];
    for (var i = 0; i < keys.length; i++) {
      await exp(keys[i], 100 + i * 10, DateTime(2026, 11, 2));
    }
    final d = await h.dashboard.load(h.group, month: nov);
    expect(d.topCategories.length, 5);
    expect(d.topCategories.map((c) => c.spentPaise), <int>[rs(160), rs(150), rs(140), rs(130), rs(120)]);
    // a tie is broken by id
    await exp('expense.shopping', 120, DateTime(2026, 11, 2)); // ties with dining (120)
    final t = await h.dashboard.load(h.group, month: nov);
    final fifth = t.topCategories.last;
    expect(fifth.spentPaise, rs(120));
    final ids = <String>[h.sys('expense.dining'), h.sys('expense.shopping')]..sort();
    expect(fifth.categoryId, ids.first);
  });

  test('alerts: OVER first, then higher percent, then name; OK rows are not alerts', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(10000));
    Future<void> alloc(String key, int amount, int spent) async {
      await h.plans.upsertAllocation(h.group, p.id, h.sys(key), amountPaise: rs(amount));
      if (spent > 0) await exp(key, spent, DateTime(2026, 11, 2));
    }
    await alloc('expense.groceries', 1000, 850); // 85% NEARING
    await alloc('expense.dining', 1000, 950); // 95% NEARING
    await alloc('expense.transport', 1000, 1200); // 120% OVER
    await alloc('expense.health', 100, 150); // 150% OVER
    await alloc('expense.travel', 1000, 100); // OK
    final d = await h.dashboard.load(h.group, month: nov);
    expect(d.alerts.map((a) => a.categoryName), <String>['Health', 'Transport', 'Dining out', 'Groceries']);
    expect(d.alerts.first.overByPaise, rs(50));
    expect(d.alerts.every((a) => a.isBudgeted), isTrue);
  });

  test('archived plans never count; the next plan does', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(100));
    await h.plans.archive(h.group, p.id);
    expect((await h.dashboard.load(h.group, month: nov)).budget, isNull);
    final q = await h.plans.create(h.group, month: nov, totalPaise: rs(200));
    expect((await h.dashboard.load(h.group, month: nov)).budget!.planId, q.id);
  });

  test('recent: last 5 live rows of any month, newest first, soft delete removes', () async {
    for (var i = 1; i <= 7; i++) {
      await exp('expense.dining', i, DateTime(2026, 9, i), note: 'n$i');
    }
    var d = await h.dashboard.load(h.group, month: nov);
    expect(d.recent.map((t) => t.description), <String>['n7', 'n6', 'n5', 'n4', 'n3']);
    expect(d.recent.first.canModify, isTrue);
    expect(d.recent.first.createdByName, 'Asha');
    await h.transactions.delete(h.group, d.recent.first.id);
    d = await h.dashboard.load(h.group, month: nov);
    expect(d.recent.map((t) => t.description), <String>['n6', 'n5', 'n4', 'n3', 'n2']);
  });

  test('foreign group is not found; unsupported month is a validation error', () async {
    await expectLater(h.dashboard.load('nope'), throwsA(isA<DashboardNotFoundFailure>().having((e) => e.isGroupMissing, 'g', isTrue)));
    await expectLater(h.dashboard.load(h.group, month: const PlanMonth(2019, 1)), throwsA(isA<DashboardValidationFailure>()));
  });
}
