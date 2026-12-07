import 'dart:async';

import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The filters on screen in Activity (type chips, category, date range, search). In memory only.
class ActivityFilters extends Notifier<TransactionFilters> {
  @override
  TransactionFilters build() => TransactionFilters.none;

  void set(TransactionFilters filters) => state = filters;

  void clear() => state = TransactionFilters.none;
}

final NotifierProvider<ActivityFilters, TransactionFilters>
    activityFiltersProvider =
    NotifierProvider<ActivityFilters, TransactionFilters>(ActivityFilters.new);

/// The pages loaded so far for one [TransactionsQuery].
class ActivityList {
  const ActivityList({
    required this.items,
    required this.totals,
    required this.dayTotals,
    required this.nextPage,
    required this.hasNext,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<Transaction> items;

  /// Totals of the WHOLE filtered set (all pages), from the newest response.
  final TransactionTotals totals;

  /// Full day totals (inside the filters) for every date seen so far, by date.
  final Map<DateTime, DayTotal> dayTotals;
  final int nextPage;
  final bool hasNext;
  final bool loadingMore;

  /// Message when the last "load more" failed (the loaded rows stay on screen).
  final String? loadMoreError;

  ActivityList copyWith({
    List<Transaction>? items,
    TransactionTotals? totals,
    Map<DateTime, DayTotal>? dayTotals,
    int? nextPage,
    bool? hasNext,
    bool? loadingMore,
    Object? loadMoreError = _keep,
  }) =>
      ActivityList(
        items: items ?? this.items,
        totals: totals ?? this.totals,
        dayTotals: dayTotals ?? this.dayTotals,
        nextPage: nextPage ?? this.nextPage,
        hasNext: hasNext ?? this.hasNext,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: identical(loadMoreError, _keep)
            ? this.loadMoreError
            : loadMoreError as String?,
      );
}

const Object _keep = Object();

/// Loads page 0 on build and further pages on [loadMore]. Pull-to-refresh and writes invalidate it (back to page
/// 0), so a stale list never survives a change.
class ActivityListNotifier
    extends AutoDisposeFamilyAsyncNotifier<ActivityList, TransactionsQuery> {
  @override
  Future<ActivityList> build(TransactionsQuery arg) async {
    final page = await ref
        .watch(transactionsRepositoryProvider)
        .list(arg.groupId, arg.filters, page: 0);
    return ActivityList(
      items: page.items,
      totals: page.totals,
      dayTotals: <DateTime, DayTotal>{
        for (final d in page.dayTotals) d.date: d
      },
      nextPage: 1,
      hasNext: page.hasNext,
    );
  }

  /// Appends the next page. No-op while loading, at the end, or before the first page arrived.
  Future<void> loadMore() async {
    final current = state.valueOrNull;
    if (current == null || current.loadingMore || !current.hasNext) return;
    state = AsyncData<ActivityList>(
        current.copyWith(loadingMore: true, loadMoreError: null));
    try {
      final page = await ref
          .read(transactionsRepositoryProvider)
          .list(arg.groupId, arg.filters, page: current.nextPage);
      final seen = <String>{for (final t in current.items) t.id};
      state = AsyncData<ActivityList>(current.copyWith(
        items: <Transaction>[
          ...current.items,
          for (final t in page.items)
            if (seen.add(t.id)) t,
        ],
        totals: page.totals,
        dayTotals: <DateTime, DayTotal>{
          ...current.dayTotals,
          for (final d in page.dayTotals) d.date: d,
        },
        nextPage: current.nextPage + 1,
        hasNext: page.hasNext,
        loadingMore: false,
        loadMoreError: null,
      ));
    } catch (e) {
      state = AsyncData<ActivityList>(
          current.copyWith(loadingMore: false, loadMoreError: e.toString()));
    }
  }
}

final AutoDisposeAsyncNotifierProviderFamily<ActivityListNotifier, ActivityList,
        TransactionsQuery> activityListProvider =
    AsyncNotifierProvider.autoDispose
        .family<ActivityListNotifier, ActivityList, TransactionsQuery>(
            ActivityListNotifier.new);

/// Reloads every Activity list and, because a write changes the spend, every plan summary (the Budget tab and
/// later Home read them). Call after a create, edit or delete, or when the server said the list is out of date.
void refreshTransactions(WidgetRef ref) {
  ref.invalidate(activityListProvider);
  refreshPlans(ref);
}
