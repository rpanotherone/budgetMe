import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/budgets/data/plans_repository.dart';
import 'package:spenticals/features/home/application/dashboard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The month the Budget tab shows, when the user moved away from the current month. Null = the current month of the
/// clock. In memory only.
class SelectedPlanMonth extends Notifier<PlanMonth?> {
  @override
  PlanMonth? build() => null;

  void select(PlanMonth? month) => state = month;
}

final NotifierProvider<SelectedPlanMonth, PlanMonth?>
    selectedPlanMonthProvider =
    NotifierProvider<SelectedPlanMonth, PlanMonth?>(SelectedPlanMonth.new);

/// The month on screen: the picked one, otherwise the clock's current month.
final Provider<PlanMonth> viewedPlanMonthProvider = Provider<PlanMonth>(
  (ref) =>
      ref.watch(selectedPlanMonthProvider) ??
      PlanMonth.fromDate(ref.watch(clockProvider)()),
);

/// The summary of the ACTIVE plan of one group and month (what the Budget tab, and later Home and Reports, show).
/// Data is null when that month has no active plan (`404 No plan for this month` is an empty state, not an error);
/// loading and error come from the AsyncValue.
final AutoDisposeFutureProviderFamily<PlanSummary?, PlanKey>
    currentPlanProvider =
    FutureProvider.autoDispose.family<PlanSummary?, PlanKey>((ref, key) async {
  try {
    return await ref
        .watch(plansRepositoryProvider)
        .current(key.groupId, month: key.month);
  } on PlanNotFoundFailure catch (e) {
    if (e.isNoPlanForMonth) return null;
    rethrow;
  }
});

/// A group's plans for one [PlansQuery] (the plain list endpoint).
final AutoDisposeFutureProviderFamily<List<Plan>, PlansQuery>
    plansListProvider =
    FutureProvider.autoDispose.family<List<Plan>, PlansQuery>(
  (ref, q) => ref.watch(plansRepositoryProvider).list(
        q.groupId,
        month: q.month,
        includeArchived: q.includeArchived,
      ),
);

/// Reloads every plan summary and list (after a write, or when the server said the screen is out of date). Home's
/// dashboard shows the budget, top categories and alerts, so it reloads too (also after every transaction write,
/// because `refreshTransactions` calls this).
void refreshPlans(WidgetRef ref) {
  ref.invalidate(currentPlanProvider);
  ref.invalidate(plansListProvider);
  refreshDashboard(ref);
}
