import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/recurring/data/recurring_models.dart';
import 'package:spenticals/features/recurring/data/recurring_repository.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/home/application/dashboard_providers.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/notifications/application/notifications_providers.dart';
import 'package:spenticals/features/notifications/data/notification_store.dart';

/// Rules of the current group.
final AutoDisposeFutureProvider<List<RecurringRule>> recurringRulesProvider =
    FutureProvider.autoDispose<List<RecurringRule>>((ref) async {
  final group = await ref.watch(currentGroupProvider.future);
  return ref.watch(recurringRepositoryProvider).list(group.id);
});

/// Adds what came due, once per signed-in session (the provider is kept alive; it re-runs after a new unlock because
/// the repository providers are rebuilt). Reloads Activity and the plans when something was added. A failure here
/// never blocks the app: the next session tries again.
final FutureProvider<RecurringRun> recurringCatchUpProvider = FutureProvider<RecurringRun>((ref) async {
  // Plain server mode (web, development): the server job adds them. Phone profiles catch up themselves.
  if (!ref.watch(profileAppProvider)) return RecurringRun.none;
  try {
    final group = await ref.watch(currentGroupProvider.future);
    final run = await ref.watch(recurringRepositoryProvider).processDue(group.id);
    if (run.created > 0) {
      final now = ref.read(clockProvider)();
      await ref.read(notificationStoreProvider).addEvent(
            ref.read(notificationScopeProvider),
            LoggedEvent(
              id: 'recurring:${now.millisecondsSinceEpoch}',
              title: run.created == 1 ? '1 recurring item added' : '${run.created} recurring items added',
              body: 'See them in Activity.',
              atMs: now.millisecondsSinceEpoch,
            ),
          );
      ref.invalidate(notificationsProvider);
      ref.invalidate(activityListProvider);
      ref.invalidate(recurringRulesProvider);
      ref.invalidate(currentPlanProvider);
      ref.invalidate(plansListProvider);
      ref.invalidate(dashboardProvider);
    }
    return run;
  } catch (_) {
    return RecurringRun.none;
  }
});
