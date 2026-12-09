import 'package:flutter_test/flutter_test.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/notifications/data/notification_store.dart';

import '../../support/local_db.dart';

void main() {
  test('alerts follow the budget status; ids are stable so read ones stay read', () async {
    final h = await LocalHarness.create();
    addTearDown(h.close);
    const nov = PlanMonth(2026, 11);
    final p = await h.plans.create(h.group, month: nov, totalPaise: 1000000);
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.groceries'), amountPaise: 100000);
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.dining'), amountPaise: 100000);
    await h.plans.upsertAllocation(h.group, p.id, h.sys('expense.travel'), amountPaise: 100000);
    Future<void> spend(String key, int paise) => h.transactions.create(h.group,
        type: CategoryType.expense, amountPaise: paise, categoryId: h.sys(key), date: DateTime(2026, 11, 3));
    await spend('expense.groceries', 85000); // nearing
    await spend('expense.dining', 120000); // over
    await spend('expense.travel', 10000); // fine

    final summary = await h.plans.current(h.group, month: nov);
    List<dynamic> run(Set<String> read) => buildNotifications(
        groupId: h.group,
        summary: summary,
        events: const <LoggedEvent>[LoggedEvent(id: 'recurring:1', title: '1 recurring item added', body: '', atMs: 0)],
        readIds: read,
        now: fixedNow());

    final first = buildNotifications(
        groupId: h.group,
        summary: summary,
        events: const <LoggedEvent>[],
        readIds: const <String>{},
        now: fixedNow());
    expect(first.map((n) => n.title), hasLength(2));
    expect(first.any((n) => n.title.endsWith('is over budget')), isTrue);
    expect(first.any((n) => n.title.endsWith('is at 85%')), isTrue);
    expect(first.every((n) => n.unread), isTrue);

    final again = run(first.map((n) => n.id).toSet());
    expect(again, hasLength(3));
    expect(again.where((n) => n.unread as bool), hasLength(1)); // only the recurring notice
  });
}
