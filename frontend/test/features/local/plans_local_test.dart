import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/local_db.dart';

const PlanMonth nov = PlanMonth(2026, 11);
const PlanMonth oct = PlanMonth(2026, 10);

int rs(int rupees) => rupees * 100;

void main() {
  late LocalHarness h;
  setUp(() async => h = await LocalHarness.create());
  tearDown(() => h.close());

  Matcher conflict([String? part]) => throwsA(isA<PlanConflictFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));
  Matcher invalid([String? part]) => throwsA(isA<PlanValidationFailure>()
      .having((e) => e.message, 'message', contains(part ?? '')));

  Future<void> spend(String key, int rupees, DateTime date) => h.transactions
      .create(h.group,
          type: CategoryType.expense,
          amountPaise: rs(rupees),
          categoryId: h.sys(key),
          date: date)
      .then((_) {});

  test('create: default name, zero total, one active plan per month', () async {
    final p = await h.plans.create(h.group, month: nov);
    expect(p.name, 'November 2026 budget');
    expect(p.totalPaise, 0);
    expect(p.month, nov);
    expect(p.archived, isFalse);
    await expectLater(h.plans.create(h.group, month: nov, totalPaise: 5), conflict('already has a plan'));
    await expectLater(h.plans.create(h.group, month: const PlanMonth(2019, 12)), invalid('between'));
    await expectLater(h.plans.create(h.group, month: oct, totalPaise: -1), invalid('negative'));
    await expectLater(h.plans.create(h.group, month: oct, totalPaise: maxTotalPaise + 1), invalid('more than'));
    final named = await h.plans.create(h.group, month: oct, name: '  Diwali  ');
    expect(named.name, 'Diwali');
  });

  test('archived plan frees the month: new plan, then restore is refused', () async {
    final first = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    final archived = await h.plans.archive(h.group, first.id);
    expect(archived.archived, isTrue);
    expect((await h.plans.archive(h.group, first.id)).archived, isTrue); // idempotent
    final second = await h.plans.create(h.group, month: nov, totalPaise: rs(2000));
    await expectLater(h.plans.restore(h.group, first.id), conflict('already has a plan'));
    expect((await h.plans.list(h.group, month: nov)).map((p) => p.id), <String>[second.id]);
    final all = await h.plans.list(h.group, month: nov, includeArchived: true);
    expect(all.map((p) => p.id), <String>[second.id, first.id]); // active first
    await h.plans.archive(h.group, second.id);
    expect((await h.plans.restore(h.group, first.id)).archived, isFalse);
    await expectLater(h.plans.update(h.group, second.id, name: 'x'), conflict('archived'));
    await expectLater(
        h.plans.upsertAllocation(h.group, second.id, h.sys('expense.dining'), amountPaise: rs(1)),
        conflict('archived'));
  });

  test('list is newest month first', () async {
    await h.plans.create(h.group, month: oct);
    await h.plans.create(h.group, month: nov);
    await h.plans.create(h.group, month: const PlanMonth(2027, 1));
    expect((await h.plans.list(h.group)).map((p) => p.month.period), <String>['2027-01', '2026-11', '2026-10']);
  });

  test('update: needs a field, total cannot go below allocated', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    await expectLater(h.plans.update(h.group, p.id), invalid('Provide a field'));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: rs(600));
    await expectLater(h.plans.update(h.group, p.id, totalPaise: rs(500)), conflict('cannot be less'));
    final u = await h.plans.update(h.group, p.id, totalPaise: rs(600), name: 'N');
    expect((u.totalPaise, u.name, u.allocatedPaise, u.unallocatedPaise), (rs(600), 'N', rs(600), 0));
  });

  test('pre-plan expenses of the month count, other months and income do not', () async {
    await spend('expense.groceries', 300, DateTime(2026, 11, 2)); // before the plan exists
    await spend('expense.groceries', 99, DateTime(2026, 10, 31));
    await spend('expense.groceries', 99, DateTime(2026, 12, 1));
    await h.transactions.create(h.group,
        type: CategoryType.income, amountPaise: rs(5000), categoryId: h.sys('income.salary'), date: DateTime(2026, 11, 1));
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(10000));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: rs(1000));
    await spend('expense.dining', 200, DateTime(2026, 11, 30)); // last day counts
    final s = await h.plans.summary(h.group, p.id);
    expect(s.spentPaise, rs(500));
    expect(s.remainingPaise, rs(9500));
    expect(s.categories.single.spentPaise, rs(300));
    expect(s.spentOutsideAllocationsPaise, rs(200));
    expect(s.percentUsed, 5.0);
    expect(s.status, BudgetStatus.ok);
    expect(s.allocatedPaise, rs(1000));
    expect(s.unallocatedPaise, rs(9000));
  });

  test('parent allocation rolls up sub-category spending; sub-category allocation does not take the parent', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(10000));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: rs(1000));
    await spend('expense.groceries.milk_dairy', 150, DateTime(2026, 11, 5));
    await spend('expense.groceries', 50, DateTime(2026, 11, 6));
    var s = await h.plans.summary(h.group, p.id);
    expect(s.categories.single.spentPaise, rs(200));
    expect(s.spentOutsideAllocationsPaise, 0);

    final q = await h.plans.create(h.group, month: oct, totalPaise: rs(10000));
    await h.plans.upsertAllocation(h.group, q.id, h.sys('expense.groceries.milk_dairy'), amountPaise: rs(500));
    await spend('expense.groceries.milk_dairy', 70, DateTime(2026, 10, 5));
    await spend('expense.groceries', 30, DateTime(2026, 10, 6));
    s = await h.plans.summary(h.group, q.id);
    expect(s.categories.single.spentPaise, rs(70));
    expect(s.categories.single.parentCategoryId, h.sys('expense.groceries'));
    expect(s.spentOutsideAllocationsPaise, rs(30));
  });

  test('soft-deleted transactions are excluded from spend', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: rs(500));
    final t = await h.transactions.create(h.group,
        type: CategoryType.expense, amountPaise: rs(100), categoryId: h.sys('expense.dining'), date: DateTime(2026, 11, 4));
    expect((await h.plans.summary(h.group, p.id)).spentPaise, rs(100));
    await h.transactions.delete(h.group, t.id);
    expect((await h.plans.summary(h.group, p.id)).spentPaise, 0);
  });

  test('thresholds: 75/80/90 only, default 80, NEARING from the threshold, OVER above 100%', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(10000));
    final g = h.sys('expense.groceries');
    await expectLater(h.plans.upsertAllocation(h.group, p.id, g, amountPaise: rs(100), thresholdPct: 70), invalid('75, 80 or 90'));
    var a = await h.plans.upsertAllocation(h.group, p.id, g, amountPaise: rs(1000));
    expect(a.alertThresholdPct, 80);
    a = await h.plans.setThreshold(h.group, p.id, g, 90);
    expect(a.alertThresholdPct, 90);
    await expectLater(h.plans.setThreshold(h.group, p.id, g, 85), invalid());
    await expectLater(h.plans.setThreshold(h.group, p.id, h.sys('expense.dining'), 75),
        throwsA(isA<PlanNotFoundFailure>().having((e) => e.message, 'm', 'Allocation not found')));
    Future<CategorySpend> row() async => (await h.plans.summary(h.group, p.id)).categories.single;
    await spend('expense.groceries', 899, DateTime(2026, 11, 5));
    expect((await row()).status, BudgetStatus.ok); // 89.9% < 90
    await spend('expense.groceries', 1, DateTime(2026, 11, 5));
    expect((await row()).status, BudgetStatus.nearing); // exactly 90%
    await spend('expense.groceries', 100, DateTime(2026, 11, 5));
    expect((await row()).status, BudgetStatus.nearing); // exactly 100% is still NEARING
    await spend('expense.groceries', 1, DateTime(2026, 11, 5));
    final r = await row();
    expect(r.status, BudgetStatus.over);
    expect(r.remainingPaise, -rs(1));
    expect(r.percentUsed, 100.1);
    // default threshold when reset with a null value
    a = await h.plans.upsertAllocation(h.group, p.id, g, amountPaise: rs(1000));
    expect(a.alertThresholdPct, 80);
  });

  test('allocation validation: overflow, amounts, income, duplicates, parent and child together', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    final g = h.sys('expense.groceries');
    await h.plans.upsertAllocation(h.group, p.id, g, amountPaise: rs(600));
    await expectLater(h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: rs(401)), conflict('more than the plan total'));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: rs(400)); // exactly the total
    await expectLater(h.plans.upsertAllocation(h.group, p.id, g, amountPaise: 0), invalid('greater than 0'));
    await expectLater(h.plans.upsertAllocation(h.group, p.id, g, amountPaise: maxAllocationPaise + 1), invalid('more than'));
    await expectLater(h.plans.upsertAllocation(h.group, p.id, h.sys('income.salary'), amountPaise: rs(1)), invalid('expense categories'));
    await expectLater(h.plans.upsertAllocation(h.group, p.id, 'nope', amountPaise: rs(1)),
        throwsA(isA<PlanNotFoundFailure>().having((e) => e.isCategoryMissing, 'cat', isTrue)));
    final q = await h.plans.create(h.group, month: oct, totalPaise: rs(1000));
    await h.plans.upsertAllocation(h.group, q.id, g, amountPaise: rs(100));
    await expectLater(h.plans.upsertAllocation(h.group, q.id, h.sys('expense.groceries.milk_dairy'), amountPaise: rs(50)), conflict('cannot both'));
    final milk = await h.plans.create(h.group, month: const PlanMonth(2026, 9), totalPaise: rs(1000));
    await h.plans.upsertAllocation(h.group, milk.id, h.sys('expense.groceries.milk_dairy'), amountPaise: rs(50));
    await expectLater(h.plans.upsertAllocation(h.group, milk.id, g, amountPaise: rs(50)), conflict('cannot both'));
    // raising an existing allocation re-checks the sum
    await expectLater(h.plans.upsertAllocation(h.group, p.id, g, amountPaise: rs(700)), conflict('more than the plan total'));
  });

  test('archived and hidden categories cannot get a NEW allocation but keep an existing one', () async {
    final custom = await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense);
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    await h.plans.upsertAllocation(h.group, p.id, custom.id, amountPaise: rs(100));
    await h.categories.archive(h.group, custom.id);
    await h.plans.upsertAllocation(h.group, p.id, custom.id, amountPaise: rs(200)); // existing: allowed
    final list = await h.plans.allocations(h.group, p.id);
    expect(list.allocations.single.categoryArchived, isTrue);
    final q = await h.plans.create(h.group, month: oct, totalPaise: rs(1000));
    await expectLater(h.plans.upsertAllocation(h.group, q.id, custom.id, amountPaise: rs(1)), conflict('archived'));
    await h.categories.hide(h.group, h.sys('expense.groceries'));
    await expectLater(h.plans.upsertAllocation(h.group, q.id, h.sys('expense.groceries.milk_dairy'), amountPaise: rs(1)), conflict('hidden'));
  });

  test('bulk replace: removes missing, can change the total, is atomic', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    await h.plans.replaceAllocations(h.group, p.id, const <AllocationDraft>[
      AllocationDraft(categoryId: 'a', amountPaise: 1),
    ].take(0).toList());
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: rs(300));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: rs(200));
    final r = await h.plans.replaceAllocations(
      h.group,
      p.id,
      <AllocationDraft>[
        AllocationDraft(categoryId: h.sys('expense.dining'), amountPaise: rs(900), alertThresholdPct: 75),
        AllocationDraft(categoryId: h.sys('expense.health'), amountPaise: rs(100)),
      ],
    );
    expect(r.allocations.map((a) => a.categoryId), <String>[h.sys('expense.dining'), h.sys('expense.health')]);
    expect(r.allocations.first.alertThresholdPct, 75);
    expect(r.allocatedPaise, rs(1000));
    // a failing replace changes nothing (overflow, then duplicate)
    await expectLater(
        h.plans.replaceAllocations(h.group, p.id, <AllocationDraft>[AllocationDraft(categoryId: h.sys('expense.travel'), amountPaise: rs(2000))]),
        conflict());
    await expectLater(
        h.plans.replaceAllocations(h.group, p.id, <AllocationDraft>[
          AllocationDraft(categoryId: h.sys('expense.travel'), amountPaise: rs(1)),
          AllocationDraft(categoryId: h.sys('expense.travel'), amountPaise: rs(2)),
        ]),
        invalid('only once'));
    expect((await h.plans.allocations(h.group, p.id)).allocations.length, 2);
    // new total in the same call is what the sum is checked against
    final raised = await h.plans.replaceAllocations(
        h.group, p.id, <AllocationDraft>[AllocationDraft(categoryId: h.sys('expense.travel'), amountPaise: rs(1500))],
        totalPaise: rs(2000));
    expect((raised.totalPaise, raised.allocations.length), (rs(2000), 1));
    expect((await h.plans.get(h.group, p.id)).totalPaise, rs(2000));
    final cleared = await h.plans.replaceAllocations(h.group, p.id, const <AllocationDraft>[]);
    expect(cleared.allocations, isEmpty);
    expect((await h.plans.get(h.group, p.id)).allocationCount, 0);
  });

  test('delete allocation; delete plan blocked by transactions', () async {
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(1000));
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: rs(100));
    await h.plans.deleteAllocation(h.group, p.id, h.sys('expense.dining'));
    await expectLater(h.plans.deleteAllocation(h.group, p.id, h.sys('expense.dining')), throwsA(isA<PlanNotFoundFailure>()));
    final t = await h.transactions.create(h.group,
        type: CategoryType.expense, amountPaise: rs(5), categoryId: h.sys('expense.dining'), date: DateTime(2026, 11, 4));
    await expectLater(h.plans.delete(h.group, p.id), conflict('has transactions'));
    await h.transactions.delete(h.group, t.id); // soft-deleted rows still link to the plan
    await expectLater(h.plans.delete(h.group, p.id), conflict('has transactions'));
    final empty = await h.plans.create(h.group, month: oct);
    await h.plans.delete(h.group, empty.id);
    await expectLater(h.plans.get(h.group, empty.id), throwsA(isA<PlanNotFoundFailure>().having((e) => e.isPlanMissing, 'p', isTrue)));
    await h.plans.create(h.group, month: oct); // the month is free again
  });

  test('copy previous month: total, allocations, skipped archived/hidden categories', () async {
    final prev = await h.plans.create(h.group, month: oct, totalPaise: rs(5000));
    final pets = await h.categories.create(h.group, name: 'Pets', type: CategoryType.expense);
    await h.plans.upsertAllocation(h.group, prev.id, h.sys('expense.groceries'), amountPaise: rs(1000), thresholdPct: 90);
    await h.plans.upsertAllocation(h.group, prev.id, h.sys('expense.dining'), amountPaise: rs(500));
    await h.plans.upsertAllocation(h.group, prev.id, pets.id, amountPaise: rs(300));
    await h.categories.archive(h.group, pets.id);
    await h.categories.hide(h.group, h.sys('expense.dining'));
    final copy = await h.plans.create(h.group, month: nov, copyFromPrevious: true);
    expect(copy.totalPaise, rs(5000));
    expect(copy.copiedAllocations, 1);
    expect(copy.skippedAllocations, 2);
    final a = await h.plans.allocations(h.group, copy.id);
    expect(a.allocations.single.categoryId, h.sys('expense.groceries'));
    expect(a.allocations.single.alertThresholdPct, 90);
    expect(a.allocations.single.amountPaise, rs(1000));
    // explicit total wins; no previous plan is a 404; a too small explicit total rolls the whole create back
    await h.plans.archive(h.group, copy.id);
    final custom = await h.plans.create(h.group, month: nov, copyFromPrevious: true, totalPaise: rs(2000));
    expect(custom.totalPaise, rs(2000));
    await expectLater(h.plans.create(h.group, month: const PlanMonth(2027, 3), copyFromPrevious: true),
        throwsA(isA<PlanNotFoundFailure>().having((e) => e.isNoPreviousPlan, 'prev', isTrue)));
    await h.plans.archive(h.group, custom.id);
    await expectLater(h.plans.create(h.group, month: nov, copyFromPrevious: true, totalPaise: rs(500)), conflict('more than the plan total'));
    expect((await h.plans.list(h.group, month: nov)).isEmpty, isTrue);
  });

  test('current: active plan of the month, no plan is a typed empty state, clock default', () async {
    await expectLater(h.plans.current(h.group, month: nov),
        throwsA(isA<PlanNotFoundFailure>().having((e) => e.isNoPlanForMonth, 'no plan', isTrue)));
    final p = await h.plans.create(h.group, month: nov, totalPaise: rs(100));
    expect((await h.plans.current(h.group)).plan.id, p.id); // clock is 15 Nov 2026
    await h.plans.archive(h.group, p.id);
    await expectLater(h.plans.current(h.group, month: nov), throwsA(isA<PlanNotFoundFailure>()));
  });

  test('plan total of zero: any spending is OVER and percent is null', () async {
    final p = await h.plans.create(h.group, month: nov);
    expect((await h.plans.summary(h.group, p.id)).status, BudgetStatus.ok);
    await spend('expense.dining', 1, DateTime(2026, 11, 4));
    final s = await h.plans.summary(h.group, p.id);
    expect(s.status, BudgetStatus.over);
    expect(s.percentUsed, isNull);
  });

  test('foreign group', () async {
    await expectLater(h.plans.list('nope'), throwsA(isA<PlanNotFoundFailure>().having((e) => e.isGroupMissing, 'g', isTrue)));
  });
}
