import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/features/budgets/application/plans_providers.dart';
import 'package:spenticals/features/budgets/data/plan_failure.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What [reportPlanFailure] did, so a caller can also leave a screen that no longer makes sense.
enum PlanFailureOutcome {
  /// The group is gone for this user (selection reset to the personal group, lists reloaded).
  groupGone,

  /// The plan no longer exists (someone deleted it); the lists were refreshed.
  planGone,

  /// The role does not allow writes (a VIEWER, or the role changed); groups and plans were reloaded.
  notAllowed,

  /// The server refused with 409; its message was shown. The screen is still valid.
  conflict,

  /// Anything else (400, network, 404 no previous plan, ...): a message was shown.
  other,
}

/// Standard handling of a failed plan call (same pattern as Groups and Categories):
/// - 404 `Group not found`: back to the personal group, "That group is no longer available to you.".
/// - 404 `Plan not found`: refresh, "That plan no longer exists. The page was refreshed.".
/// - 404 `Category not found`: the category list reloads and the message is shown.
/// - 403: dialog "Not allowed" with the server message and "Your role may have changed."; groups reload.
/// - 409: dialog "This cannot be done yet" with the server message verbatim.
/// - anything else: the message in a SnackBar.
Future<PlanFailureOutcome> reportPlanFailure(
  BuildContext context,
  WidgetRef ref,
  Object error,
) async {
  if (!context.mounted) return PlanFailureOutcome.other;
  if (error is PlanNotFoundFailure) {
    if (error.isGroupMissing) {
      ref.read(selectedGroupIdProvider.notifier).select(null);
      ref.invalidate(groupsListProvider);
      refreshPlans(ref);
      showGroupSnack(context, 'That group is no longer available to you.');
      return PlanFailureOutcome.groupGone;
    }
    if (error.isPlanMissing || error.isNoPlanForMonth) {
      refreshPlans(ref);
      showGroupSnack(
          context, 'That plan no longer exists. The page was refreshed.');
      return PlanFailureOutcome.planGone;
    }
    if (error.isCategoryMissing) ref.invalidate(categoryListProvider);
    showGroupSnack(context, error.message);
    return PlanFailureOutcome.other;
  }
  if (error is PlanForbiddenFailure) {
    ref.invalidate(groupsListProvider);
    refreshPlans(ref);
    await showGroupProblem(context,
        title: 'Not allowed',
        message: '${_sentence(error.message)} Your role may have changed.');
    return PlanFailureOutcome.notAllowed;
  }
  if (error is PlanConflictFailure) {
    refreshPlans(ref);
    await showGroupProblem(context,
        title: 'This cannot be done yet', message: error.message);
    return PlanFailureOutcome.conflict;
  }
  final message = error is PlanFailure ? error.message : apiErrorMessage(error);
  showGroupSnack(context, message);
  return PlanFailureOutcome.other;
}

/// Runs [action], refreshes the plans and shows [success]; failures go to [reportPlanFailure]. Returns whether it
/// worked.
Future<bool> runPlanAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return false;
    await reportPlanFailure(context, ref, error);
    return false;
  }
  refreshPlans(ref);
  if (success != null && context.mounted) showGroupSnack(context, success);
  return true;
}

/// Server messages carry no final full stop; add one so sentences can be joined.
String _sentence(String message) {
  final m = message.trim();
  return m.endsWith('.') || m.endsWith('!') || m.endsWith('?') ? m : '$m.';
}
