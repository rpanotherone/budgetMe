import 'dart:async';

import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class DashboardData {
  const DashboardData({
    required this.monthLabel,
    required this.budget,
    required this.spent,
    required this.income,
    required this.topCategories,
    required this.recent,
    required this.insight,
  });

  final String monthLabel;
  final double budget;
  final double spent;
  final double income;
  final List<MockCategory> topCategories;
  final List<MoneyEntry> recent;
  final String? insight;

  double get left => budget - spent;
  double get savings => income - spent;
  double get usedFraction => budget <= 0 ? 0 : (spent / budget).clamp(0, 1);

  /// Unclamped percent used (111 when over budget).
  int get percentUsed => budget <= 0 ? 0 : (spent / budget * 100).round();
  bool get overBudget => budget > 0 && spent > budget;
  double get overBy => spent - budget;
  bool get isEmpty => recent.isEmpty && spent == 0 && income == 0;
}

abstract class DashboardRepository {
  Future<DashboardData> load();
}

/// MOCK dashboard (see UI_PLACEHOLDERS.md). Replace with the dashboard API repository in module 6.
class MockDashboardRepository implements DashboardRepository {
  MockDashboardRepository(this._now, this._scenario);

  final DateTime Function() _now;
  final MockScenario _scenario;

  @override
  Future<DashboardData> load() async {
    final now = _now();
    switch (_scenario) {
      case MockScenario.loading:
        return Completer<DashboardData>().future; // never completes
      case MockScenario.error:
        throw DioException(
          requestOptions: RequestOptions(path: '/mock'),
          type: DioExceptionType.connectionError,
        );
      case MockScenario.empty:
        return DashboardData(
          monthLabel: monthYear(now),
          budget: 60000,
          spent: 0,
          income: 0,
          topCategories: const <MockCategory>[],
          recent: const <MoneyEntry>[],
          insight:
              'Add a few expenses and BudgetMe will start spotting patterns for you.',
        );
      case MockScenario.data:
      case MockScenario.overBudget:
        final over = _scenario == MockScenario.overBudget;
        final today = DateTime(now.year, now.month, now.day);
        MockCategory cat(String id) =>
            mockCategories.firstWhere((c) => c.id == id);
        return DashboardData(
          monthLabel: monthYear(now),
          budget: 60000,
          spent: over ? 66800 : 42800,
          income: 85000,
          topCategories: <MockCategory>[
            cat('dining'),
            cat('groceries'),
            cat('transport'),
          ],
          recent: <MoneyEntry>[
            MoneyEntry(
              id: 'm1',
              title: 'Pizza Palace',
              category: cat('dining'),
              type: MoneyEntryType.expense,
              amount: 680,
              date: today.add(const Duration(hours: 19, minutes: 30)),
            ),
            MoneyEntry(
              id: 'm3',
              title: 'Reliance Fresh',
              category: cat('groceries'),
              type: MoneyEntryType.expense,
              amount: 1250,
              date: today
                  .subtract(const Duration(days: 1))
                  .add(const Duration(hours: 18, minutes: 5)),
            ),
            MoneyEntry(
              id: 'm4',
              title: 'Salary Credit',
              category: cat('salary'),
              type: MoneyEntryType.income,
              amount: 85000,
              date: today
                  .subtract(const Duration(days: 12))
                  .add(const Duration(hours: 9)),
            ),
          ],
          insight:
              'Dining spend is 40% above last month. At this rate you may overshoot by ₹2,100.',
        );
    }
  }
}

final dashboardRepositoryProvider =
    Provider.family<DashboardRepository, MockScenario>(
  (ref, scenario) =>
      MockDashboardRepository(ref.watch(clockProvider), scenario),
);

final dashboardProvider =
    FutureProvider.autoDispose.family<DashboardData, MockScenario>(
  (ref, scenario) => ref.watch(dashboardRepositoryProvider(scenario)).load(),
);
