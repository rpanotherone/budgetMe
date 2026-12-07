import 'dart:async';

import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/home/data/dashboard_failure.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:spenticals/features/home/data/mock_dashboard_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Overrides that serve Home from `MockDashboardRepository`, which derives the dashboard from the transactions, plans
/// and categories test doubles of the same harness (so the seeded demo rows, the seeded plan and any write made in a
/// test show up). Pass [repo] to control the data or to inject a failure.
List<Override> homeOverrides([DashboardRepository? repo]) => <Override>[
      if (repo != null)
        dashboardRepositoryProvider.overrideWithValue(repo)
      else
        dashboardRepositoryProvider.overrideWith(
          (ref) => MockDashboardRepository(
            transactions: ref.watch(transactionsRepositoryProvider),
            plans: ref.watch(plansRepositoryProvider),
            categories: ref.watch(categoriesRepositoryProvider),
          ),
        ),
    ];

/// A [DashboardRepository] that answers with a fixed [data] (hand-built, so a test can show exactly the case it
/// needs: an unbudgeted category, five rows, a long name). Counts loads, remembers the requests, can fail
/// ([failure]) and can be held ([gate]) to look at the loading state.
class StaticDashboardRepository implements DashboardRepository {
  StaticDashboardRepository(this.data, {this.failure, this.gate});

  Dashboard? data;
  DashboardFailure? failure;
  Completer<void>? gate;
  int loads = 0;
  final List<(String, PlanMonth?)> requests = <(String, PlanMonth?)>[];

  @override
  Future<Dashboard> load(String groupId, {PlanMonth? month}) async {
    loads++;
    requests.add((groupId, month));
    final g = gate;
    if (g != null) await g.future;
    final f = failure;
    if (f != null) throw f;
    return data!;
  }
}

Transaction dashTxn({
  String id = 't1',
  String groupId = 'g-personal',
  CategoryType type = CategoryType.expense,
  int amountPaise = 68000,
  DateTime? date,
  String? description = 'Pizza Palace',
  String categoryName = 'Dining out',
  bool canModify = true,
  String createdByName = 'Ada',
}) =>
    Transaction(
      id: id,
      groupId: groupId,
      type: type,
      amountPaise: amountPaise,
      date: date ?? DateTime(2026, 3, 15),
      description: description,
      categoryId: 'sys-dining',
      categoryName: categoryName,
      categoryIcon: 'restaurant',
      categoryColor: '#EF4444',
      createdById: '1',
      createdByName: createdByName,
      canModify: canModify,
      version: 0,
    );

/// A complete dashboard for March 2026 with a plan, two top categories (one budgeted, one not), one alert and two
/// recent rows. Override any block.
Dashboard sampleDashboard({
  PlanMonth month = const PlanMonth(2026, 3),
  DashboardTotals? totals,
  Object? budget = const _Unset(),
  List<DashboardCategory>? top,
  List<DashboardCategory>? alerts,
  List<Transaction>? recent,
}) =>
    Dashboard(
      month: month,
      totals: totals ??
          const DashboardTotals(
              incomePaise: 8500000, expensePaise: 482000, netPaise: 8018000),
      budget: budget is _Unset
          ? const DashboardBudget(
              planId: 'p1',
              planName: 'March 2026 budget',
              totalPaise: 6000000,
              spentPaise: 2860000,
              remainingPaise: 3140000,
              percentUsed: 47.67,
              status: BudgetStatus.ok,
            )
          : budget as DashboardBudget?,
      topCategories: top ??
          const <DashboardCategory>[
            DashboardCategory(
              categoryId: 'sys-groceries',
              categoryName: 'Groceries',
              categoryIcon: 'shopping_cart',
              categoryColor: '#10B981',
              spentPaise: 85000,
              allocatedPaise: 100000,
              percentUsed: 85,
              alertThresholdPct: 80,
              status: BudgetStatus.nearing,
            ),
            DashboardCategory(
              categoryId: 'sys-travel',
              categoryName: 'Travel',
              spentPaise: 9999,
            ),
          ],
      recent: recent ??
          <Transaction>[
            dashTxn(),
            dashTxn(
              id: 't2',
              type: CategoryType.income,
              amountPaise: 8500000,
              date: DateTime(2026, 3, 3),
              description: 'Salary credit',
              categoryName: 'Salary',
            ),
          ],
      alerts: alerts ??
          const <DashboardCategory>[
            DashboardCategory(
              categoryId: 'sys-transport',
              categoryName: 'Transport',
              categoryIcon: 'directions_car',
              categoryColor: '#3B82F6',
              spentPaise: 890000,
              allocatedPaise: 850000,
              percentUsed: 104.7,
              alertThresholdPct: 75,
              status: BudgetStatus.over,
            ),
          ],
    );

class _Unset {
  const _Unset();
}
