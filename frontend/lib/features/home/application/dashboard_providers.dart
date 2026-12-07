import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/features/budgets/data/plan_models.dart';
import 'package:spenticals/features/home/data/dashboard_models.dart';
import 'package:spenticals/features/home/data/dashboard_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The month Home shows: always the current month of the app clock (Home has no month switcher).
final Provider<PlanMonth> homeMonthProvider = Provider<PlanMonth>(
  (ref) => PlanMonth.fromDate(ref.watch(clockProvider)()),
);

/// The dashboard of one group and month (`GET /groups/{gid}/dashboard?month=`). Failures are the typed
/// `DashboardFailure`s; loading and error come from the AsyncValue.
final AutoDisposeFutureProviderFamily<Dashboard, DashboardKey>
    dashboardProvider =
    FutureProvider.autoDispose.family<Dashboard, DashboardKey>(
  (ref, key) => ref
      .watch(dashboardRepositoryProvider)
      .load(key.groupId, month: key.month),
);

/// Reloads every dashboard. Called by `refreshPlans` (so after every transaction and plan change) and by
/// pull-to-refresh.
void refreshDashboard(WidgetRef ref) => ref.invalidate(dashboardProvider);
