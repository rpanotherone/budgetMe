import 'dart:async';

import 'package:budgetme/core/mock/mock_scenario.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/features/categories/data/mock_categories.dart';
import 'package:budgetme/features/transactions/data/expense_draft_sink.dart';
import 'package:budgetme/features/transactions/data/money_entry.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TransactionsData {
  const TransactionsData({
    required this.entries,
    required this.totalOut,
    required this.totalIn,
    required this.count,
  });

  final List<MoneyEntry> entries;
  final double totalOut;
  final double totalIn;
  final int count;
}

abstract class TransactionsRepository {
  Future<TransactionsData> load();
}

/// MOCK data relative to "now" (see UI_PLACEHOLDERS.md). Replace with the Expense API repository in module 5.
class MockTransactionsRepository implements TransactionsRepository {
  MockTransactionsRepository(this._now, this._scenario);

  final DateTime Function() _now;
  final MockScenario _scenario;

  MockCategory _cat(String id) => mockCategories.firstWhere((c) => c.id == id);

  @override
  Future<TransactionsData> load() async {
    switch (_scenario) {
      case MockScenario.loading:
        return Completer<TransactionsData>().future; // never completes
      case MockScenario.error:
        throw DioException(
          requestOptions: RequestOptions(path: '/mock'),
          type: DioExceptionType.connectionError,
        );
      case MockScenario.empty:
        return const TransactionsData(
          entries: <MoneyEntry>[],
          totalOut: 0,
          totalIn: 0,
          count: 0,
        );
      case MockScenario.data:
      case MockScenario.overBudget:
        final now = _now();
        final today = DateTime(now.year, now.month, now.day);
        return TransactionsData(
          entries: <MoneyEntry>[
            MoneyEntry(
              id: 'm1',
              title: 'Pizza Palace',
              category: _cat('dining'),
              type: MoneyEntryType.expense,
              amount: 680,
              date: today.add(const Duration(hours: 19, minutes: 30)),
              meta: 'Receipt',
            ),
            MoneyEntry(
              id: 'm2',
              title: 'Big Basket',
              category: _cat('groceries'),
              type: MoneyEntryType.expense,
              amount: 2340,
              date: today
                  .subtract(const Duration(days: 1))
                  .add(const Duration(hours: 14, minutes: 15)),
              meta: 'Recurring',
            ),
            MoneyEntry(
              id: 'm3',
              title: 'BESCOM Bill',
              category: _cat('utilities'),
              type: MoneyEntryType.expense,
              amount: 1800,
              date: today
                  .subtract(const Duration(days: 1))
                  .add(const Duration(hours: 10)),
            ),
            MoneyEntry(
              id: 'm4',
              title: 'Salary Credit',
              category: _cat('salary'),
              type: MoneyEntryType.income,
              amount: 85000,
              date: today
                  .subtract(const Duration(days: 12))
                  .add(const Duration(hours: 9)),
              meta: 'Verified',
            ),
          ],
          totalOut: 42800,
          totalIn: 85000,
          count: 42,
        );
    }
  }
}

final transactionsRepositoryProvider =
    Provider.family<TransactionsRepository, MockScenario>(
  (ref, scenario) =>
      MockTransactionsRepository(ref.watch(clockProvider), scenario),
);

final transactionsProvider = FutureProvider.autoDispose
    .family<TransactionsData, MockScenario>((ref, scenario) async {
  final data = await ref.watch(transactionsRepositoryProvider(scenario)).load();
  final saved = ref.watch(savedEntriesProvider);
  if (saved.isEmpty) return data;
  var out = data.totalOut;
  var inn = data.totalIn;
  for (final e in saved) {
    if (e.type == MoneyEntryType.income) {
      inn += e.amount;
    } else {
      out += e.amount;
    }
  }
  return TransactionsData(
    entries: <MoneyEntry>[...saved, ...data.entries],
    totalOut: out,
    totalIn: inn,
    count: data.count + saved.length,
  );
});
