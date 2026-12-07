import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// In-memory [DashboardRepository] for widget tests. It does not hold data of its own: like the server it derives the
/// dashboard from the other repositories (transactions summary and list, the plan of the month, the category tree),
/// so a transaction or plan written through the test doubles shows up on the next load. Top categories are rolled up
/// into their parent and limited to 5, alerts are the NEARING / OVER allocations (OVER first, then higher percent,
/// then name), exactly as docs/home/HOME_API.md describes. Never used by the running app.
class MockDashboardRepository implements DashboardRepository {
  MockDashboardRepository({
    required this.transactions,
    required this.plans,
    required this.categories,
    this.failure,
  });

  final TransactionsRepository transactions;
  final PlansRepository plans;
  final CategoriesRepository categories;

  /// When set, every load throws it.
  DashboardFailure? failure;

  /// Number of loads (tests assert that a write caused a reload).
  int loads = 0;

  @override
  Future<Dashboard> load(String groupId, {PlanMonth? month}) async {
    loads++;
    final f = failure;
    if (f != null) throw f;
    final m = month ?? const PlanMonth(2026, 10);
    final from = DateTime(m.year, m.month, 1);
    final to = DateTime(m.year, m.month + 1, 0);
    final summary = await transactions.summary(groupId, from, to);
    final page = await transactions.list(groupId, TransactionFilters.none,
        page: 0, size: 5);

    PlanSummary? plan;
    try {
      plan = await plans.current(groupId, month: m);
    } on PlanNotFoundFailure catch (e) {
      if (!e.isNoPlanForMonth) rethrow;
    }

    final tree = await categories.list(groupId);
    final spentByTop = <String, int>{};
    for (final row in summary.categories) {
      if (row.type != CategoryType.expense || row.categoryId.isEmpty) continue;
      final key = row.parentCategoryId ?? row.categoryId;
      spentByTop[key] = (spentByTop[key] ?? 0) + row.amountPaise;
    }
    final keys = spentByTop.keys.toList()
      ..sort((a, b) {
        final c = spentByTop[b]!.compareTo(spentByTop[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    final top = <DashboardCategory>[
      for (final id in keys.take(5))
        _top(id, spentByTop[id]!, tree.find(id), plan),
    ];

    final alerts = <DashboardCategory>[];
    if (plan != null) {
      final rows = plan.categories
          .where((c) => c.status != BudgetStatus.ok)
          .toList()
        ..sort((a, b) {
          final s = (b.status == BudgetStatus.over ? 1 : 0)
              .compareTo(a.status == BudgetStatus.over ? 1 : 0);
          if (s != 0) return s;
          final p = (b.percentUsed ?? 0).compareTo(a.percentUsed ?? 0);
          return p != 0 ? p : a.categoryName.compareTo(b.categoryName);
        });
      for (final c in rows) {
        alerts.add(DashboardCategory(
          categoryId: c.categoryId,
          categoryName: c.categoryName,
          categoryIcon: c.categoryIcon,
          categoryColor: c.categoryColor,
          spentPaise: c.spentPaise,
          allocatedPaise: c.allocatedPaise,
          percentUsed: c.percentUsed,
          alertThresholdPct: c.alertThresholdPct,
          status: c.status,
        ));
      }
    }

    return Dashboard(
      month: m,
      totals: DashboardTotals(
        incomePaise: summary.totals.incomePaise,
        expensePaise: summary.totals.expensePaise,
        netPaise: summary.totals.netPaise,
      ),
      budget: plan == null
          ? null
          : DashboardBudget(
              planId: plan.plan.id,
              planName: plan.plan.name,
              totalPaise: plan.totalPaise,
              spentPaise: plan.spentPaise,
              remainingPaise: plan.remainingPaise,
              percentUsed: plan.percentUsed,
              status: plan.status,
            ),
      topCategories: top,
      recent: page.items,
      alerts: alerts,
    );
  }

  DashboardCategory _top(
      String id, int spent, Category? category, PlanSummary? plan) {
    CategorySpend? alloc;
    for (final c in plan?.categories ?? const <CategorySpend>[]) {
      if (c.categoryId == id) alloc = c;
    }
    return DashboardCategory(
      categoryId: id,
      categoryName: category?.name ?? 'Category',
      categoryIcon: category?.icon,
      categoryColor: category?.color,
      spentPaise: spent,
      allocatedPaise: alloc?.allocatedPaise,
      percentUsed: alloc?.percentUsed,
      alertThresholdPct: alloc?.alertThresholdPct,
      status: alloc?.status,
    );
  }
}
