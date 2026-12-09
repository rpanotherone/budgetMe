import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/notifications/data/notification_store.dart';
import 'package:spenticals/features/notifications/data/notifications_repository.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';
import 'package:spenticals/features/transactions/data/transaction_models.dart';
import 'package:spenticals/features/transactions/data/transactions_repository.dart';

final Provider<NotificationStore> notificationStoreProvider =
    Provider<NotificationStore>((ref) => const SharedPreferencesNotificationStore());

/// Whose notices these are: the unlocked profile (read state and the event log are kept per profile).
final Provider<String> notificationScopeProvider = Provider<String>((ref) =>
    ref.watch(activeOnlineSessionProvider)?.profileId ??
    ref.watch(activeLocalSessionProvider)?.identity.userId ??
    'default');

/// Budget alerts of the current month (the same OK / nearing / over rule as the Budget screen) and the logged events,
/// newest first. Pure, so it can be tested without a screen.
List<AppNotification> buildNotifications({
  required String groupId,
  required PlanSummary? summary,
  required List<LoggedEvent> events,
  required Set<String> readIds,
  required DateTime now,
  List<Transaction> largeSpends = const <Transaction>[],
}) {
  final out = <AppNotification>[];
  if (summary != null) {
    final period = summary.plan.month.period;
    void add(String key, BudgetStatus status, String name, int spent, int limit) {
      if (status == BudgetStatus.ok) return;
      final id = '$groupId:$period:$key:${status.apiValue}';
      final over = status == BudgetStatus.over;
      out.add(AppNotification(
        id: id,
        kind: NotificationKind.budget,
        title: over ? '$name is over budget' : '$name is at ${percentOf(spent, limit)}%',
        body: '${formatPaise(spent)} of ${formatPaise(limit)} used this month.',
        at: now,
        unread: !readIds.contains(id),
      ));
    }

    add('total', summary.status, 'Your budget', summary.spentPaise, summary.totalPaise);
    for (final c in summary.categories) {
      add(c.categoryId, c.status, c.categoryName, c.spentPaise, c.allocatedPaise);
    }
  }
  for (final t in largeSpends) {
    final id = '$groupId:large:${t.id}';
    out.add(AppNotification(
      id: id,
      kind: NotificationKind.budget,
      title: 'Large expense: ${formatPaise(t.amountPaise)}',
      body: '${t.categoryName} on ${dayMonthYear(t.date)}.',
      at: t.date,
      unread: !readIds.contains(id),
    ));
  }
  final logged = <AppNotification>[
    for (final e in events.reversed)
      AppNotification(
        id: e.id,
        kind: NotificationKind.recurring,
        title: e.title,
        body: e.body,
        at: DateTime.fromMillisecondsSinceEpoch(e.atMs),
        unread: !readIds.contains(e.id),
      ),
  ];
  return <AppNotification>[...out, ...logged];
}

/// The repository the screens use. Tests override it with [MockNotificationsRepository].
final AutoDisposeProvider<NotificationsRepository> notificationsRepositoryProvider =
    Provider.autoDispose<NotificationsRepository>((ref) => _DerivedNotifications(ref));

class _DerivedNotifications implements NotificationsRepository {
  _DerivedNotifications(this._ref);

  final Ref _ref;

  /// This month's expenses over the lowest "large expense" rule.
  Future<List<Transaction>> _largeSpends(String groupId, DateTime now) async {
    try {
      final threshold = largeSpendThreshold(await _ref.read(rulesRepositoryProvider).list(groupId));
      if (threshold == null) return const <Transaction>[];
      final filters = TransactionFilters(
          type: CategoryType.expense, from: DateTime(now.year, now.month), to: DateTime(now.year, now.month + 1, 0));
      final out = <Transaction>[];
      for (var page = 0; page < 20; page++) {
        final result = await _ref.read(transactionsRepositoryProvider).list(groupId, filters, page: page);
        out.addAll(result.items.where((t) => t.amountPaise > threshold));
        if (!result.hasNext) break;
      }
      return out;
    } catch (_) {
      return const <Transaction>[];
    }
  }

  @override
  Future<List<AppNotification>> recent() async {
    final now = _ref.read(clockProvider)();
    final scope = _ref.read(notificationScopeProvider);
    final store = _ref.read(notificationStoreProvider);
    final group = await _ref.read(currentGroupProvider.future);
    PlanSummary? summary;
    try {
      summary = await _ref.read(currentPlanProvider(PlanKey(group.id, PlanMonth.fromDate(now))).future);
    } catch (_) {
      // No budget to read (offline server, no plan): the logged events still show.
      summary = null;
    }
    return buildNotifications(
      largeSpends: await _largeSpends(group.id, now),
      groupId: group.id,
      summary: summary,
      events: await store.events(scope),
      readIds: await store.readIds(scope),
      now: now,
    );
  }
}

final AutoDisposeFutureProvider<List<AppNotification>> notificationsProvider =
    FutureProvider.autoDispose<List<AppNotification>>((ref) => ref.watch(notificationsRepositoryProvider).recent());
