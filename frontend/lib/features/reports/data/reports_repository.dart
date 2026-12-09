import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:spenticals/features/categories/data/categories_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

/// Money of one calendar month.
class MonthTotal {
  const MonthTotal({required this.month, required this.spentPaise, required this.incomePaise});

  /// The first day of the month.
  final DateTime month;
  final int spentPaise;
  final int incomePaise;

  String get label => DateFormat('MMM').format(month);
}

/// Spending of one top-level category (its sub-categories included).
class CategoryShare {
  const CategoryShare({required this.name, required this.paise});

  final String name;
  final int paise;
}

/// What the Reports screen shows for one month.
class MonthReport {
  const MonthReport({required this.months, required this.categories});

  /// Six months, oldest first; the last one is the chosen month.
  final List<MonthTotal> months;

  /// Expense categories of the chosen month, biggest first.
  final List<CategoryShare> categories;

  MonthTotal get current => months.last;
  MonthTotal get previous => months[months.length - 2];
  int get savedPaise => current.incomePaise - current.spentPaise;

  /// Change of spending against the month before, in percent; null when that month had none.
  int? get changePercent => previous.spentPaise == 0
      ? null
      : ((current.spentPaise - previous.spentPaise) * 100 / previous.spentPaise).round();
}

/// Reports are worked out from the transaction summaries, so they work the same on the phone and on the server.
Future<MonthReport> buildMonthReport({
  required String groupId,
  required DateTime month,
  required TransactionsRepository transactions,
  required CategoriesRepository categories,
}) async {
  final first = DateTime(month.year, month.month);
  final months = <MonthTotal>[];
  var shares = <CategoryShare>[];
  final tree = await categories.list(groupId, includeHidden: true, includeArchived: true);
  final names = <String, String>{
    for (final c in tree.categories) ...<String, String>{c.id: c.name},
  };
  for (var back = 5; back >= 0; back--) {
    final from = DateTime(first.year, first.month - back);
    final to = DateTime(from.year, from.month + 1, 0);
    final s = await transactions.summary(groupId, from, to);
    months.add(MonthTotal(month: from, spentPaise: s.totals.expensePaise, incomePaise: s.totals.incomePaise));
    if (back == 0) {
      final byTop = <String, int>{};
      final fallback = <String, String>{};
      for (final c in s.categories) {
        if (c.type != CategoryType.expense) continue;
        final top = c.parentCategoryId ?? c.categoryId;
        byTop[top] = (byTop[top] ?? 0) + c.amountPaise;
        fallback.putIfAbsent(top, () => c.categoryName);
      }
      shares = <CategoryShare>[
        for (final e in byTop.entries) CategoryShare(name: names[e.key] ?? fallback[e.key]!, paise: e.value),
      ]..sort((a, b) => b.paise.compareTo(a.paise));
    }
  }
  return MonthReport(months: months, categories: shares);
}

/// The month the Reports screen shows (null = this month).
final AutoDisposeFutureProviderFamily<MonthReport, DateTime> monthReportProvider =
    FutureProvider.autoDispose.family<MonthReport, DateTime>((ref, month) async {
  final group = await ref.watch(currentGroupProvider.future);
  return buildMonthReport(
    groupId: group.id,
    month: month,
    transactions: ref.watch(transactionsRepositoryProvider),
    categories: ref.watch(categoriesRepositoryProvider),
  );
});
