import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/db/app_database.dart';
import 'package:spenticals/features/budgets/data/local_plans_repository.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:spenticals/features/transactions/data/local_transactions_repository.dart';

const int dashboardTopCategories = 5;
const int dashboardRecent = 5;

/// The Home dashboard computed on the device. Port of `HomeDashboardServiceImpl` (docs/home/HOME_API.md).
class LocalDashboardRepository implements DashboardRepository {
  LocalDashboardRepository(this._db, this._plans, this._transactions);

  final AppDatabase _db;
  final LocalPlansRepository _plans;
  final LocalTransactionsRepository _transactions;

  @override
  Future<Dashboard> load(String groupId, {PlanMonth? month}) async {
    if (await _db.groupId() != groupId) {
      throw const DashboardNotFoundFailure('Group not found');
    }
    final ym = month ?? PlanMonth.fromDate(_db.clock());
    if (!ym.isSupported) {
      throw const DashboardValidationFailure(
          'year and month must be between $minPlanYear-01 and $maxPlanYear-12');
    }
    final start = monthStart(ym.year, ym.month);
    final end = monthEnd(ym.year, ym.month);
    final scope = await CategoryScope.load(_db);
    final summary = await _plans.summaryOfMonth(groupId, ym);

    final allocated = <String, CategorySpend>{
      if (summary != null) for (final r in summary.categories) r.categoryId: r,
    };
    final budget = summary == null
        ? null
        : DashboardBudget(
            planId: summary.plan.id,
            planName: summary.plan.name,
            totalPaise: summary.totalPaise,
            spentPaise: summary.spentPaise,
            remainingPaise: summary.remainingPaise,
            percentUsed: summary.percentUsed,
            status: summary.status,
          );

    final alertRows = <CategorySpend>[
      if (summary != null)
        for (final r in summary.categories)
          if (r.status != BudgetStatus.ok) r,
    ]..sort((a, b) {
        final ao = a.status == BudgetStatus.over ? 0 : 1;
        final bo = b.status == BudgetStatus.over ? 0 : 1;
        if (ao != bo) return ao.compareTo(bo);
        final p = (b.percentUsed ?? 0).compareTo(a.percentUsed ?? 0);
        return p != 0
            ? p
            : a.categoryName.toLowerCase().compareTo(b.categoryName.toLowerCase());
      });
    final alerts = <DashboardCategory>[
      for (final r in alertRows)
        DashboardCategory(
          categoryId: r.categoryId,
          categoryName: r.categoryName,
          categoryIcon: r.categoryIcon,
          categoryColor: r.categoryColor,
          spentPaise: r.spentPaise,
          allocatedPaise: r.allocatedPaise,
          percentUsed: r.percentUsed,
          alertThresholdPct: r.alertThresholdPct,
          status: r.status,
        ),
    ];

    // Month totals by type (live rows dated inside the month).
    final f = LocalTxnFilter(groupId, from: start, to: end);
    final totalRows = await _db.customSelect(
      'SELECT type, SUM(amount_paise) AS amt FROM transactions WHERE ${f.sql()} GROUP BY type',
      variables: f.vars(),
    ).get();
    var income = 0;
    var expense = 0;
    for (final r in totalRows) {
      if (r.read<String>('type') == 'EXPENSE') {
        expense += r.read<int>('amt');
      } else {
        income += r.read<int>('amt');
      }
    }

    // Top categories: expense spend rolled up into the top-level parent; uncategorised rows are skipped.
    final byRoot = <String, int>{};
    for (final r in await localSpendByCategory(_db, groupId, start, end)) {
      final cid = r.categoryId;
      if (cid == null) continue;
      final root = scope.find(cid)?.parentId ?? cid;
      byRoot[root] = (byRoot[root] ?? 0) + r.spentPaise;
    }
    final ordered = byRoot.entries.toList()
      ..sort((a, b) {
        final v = b.value.compareTo(a.value);
        return v != 0 ? v : a.key.compareTo(b.key);
      });
    final top = <DashboardCategory>[];
    for (final e in ordered.take(dashboardTopCategories)) {
      final c = scope.find(e.key);
      final a = allocated[e.key];
      top.add(DashboardCategory(
        categoryId: e.key,
        categoryName: c?.name ?? 'Uncategorised',
        categoryIcon: c?.icon,
        categoryColor: c?.color,
        spentPaise: e.value,
        allocatedPaise: a?.allocatedPaise,
        percentUsed: a?.percentUsed,
        alertThresholdPct: a?.alertThresholdPct,
        status: a?.status,
      ));
    }

    return Dashboard(
      month: ym,
      totals: DashboardTotals(
          incomePaise: income, expensePaise: expense, netPaise: income - expense),
      budget: budget,
      topCategories: top,
      recent: await _transactions.recent(groupId, dashboardRecent),
      alerts: alerts,
    );
  }
}
