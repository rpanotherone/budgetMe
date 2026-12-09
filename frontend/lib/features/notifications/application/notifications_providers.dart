import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/notifications/data/notification_store.dart';
import 'package:spenticals/features/notifications/data/notifications_repository.dart';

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
