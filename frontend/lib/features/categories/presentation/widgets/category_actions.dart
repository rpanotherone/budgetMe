import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/category_failure.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reloads every category list (after a change, or when the server said the screen is out of date).
void refreshCategories(WidgetRef ref) => ref.invalidate(categoryListProvider);

/// Standard handling of a failed category action:
/// - 404 `Group not found`: the user lost the group; go back to the personal group and say so.
/// - 404 category: it is gone; refresh the list and say so.
/// - 403: dialog with the server message (the role changed); the group list reloads so buttons match the real role.
/// - 409 (name taken, in use, has sub-categories, ...): dialog with the server message, verbatim.
/// - anything else: the message in a SnackBar.
Future<void> reportCategoryFailure(
  BuildContext context,
  WidgetRef ref,
  Object error,
) async {
  if (!context.mounted) return;
  if (error is CategoryNotFoundFailure) {
    if (error.isGroupMissing) {
      ref.read(selectedGroupIdProvider.notifier).select(null);
      ref.invalidate(groupsListProvider);
      refreshCategories(ref);
      showGroupSnack(context, 'That group is no longer available to you.');
    } else {
      refreshCategories(ref);
      showGroupSnack(
          context, 'That category no longer exists. The list was refreshed.');
    }
    return;
  }
  if (error is CategoryForbiddenFailure) {
    ref.invalidate(groupsListProvider);
    refreshCategories(ref);
    await showGroupProblem(context,
        title: 'Not allowed',
        message: '${_sentence(error.message)} Your role may have changed.');
    return;
  }
  if (error is CategoryConflictFailure) {
    refreshCategories(ref);
    await showGroupProblem(context,
        title: 'This cannot be done yet', message: error.message);
    return;
  }
  final message =
      error is CategoryFailure ? error.message : apiErrorMessage(error);
  showGroupSnack(context, message);
}

/// Runs [action], refreshes the lists and shows [success]; failures go to [reportCategoryFailure]. Returns whether
/// it worked.
Future<bool> runCategoryAction(
  BuildContext context,
  WidgetRef ref,
  Future<void> Function() action, {
  String? success,
}) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return false;
    await reportCategoryFailure(context, ref, error);
    return false;
  }
  refreshCategories(ref);
  if (success != null && context.mounted) showGroupSnack(context, success);
  return true;
}

/// Server messages carry no final full stop; add one so sentences can be joined.
String _sentence(String message) {
  final m = message.trim();
  return m.endsWith('.') || m.endsWith('!') || m.endsWith('?') ? m : '$m.';
}
