import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/application/categories_providers.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:spenticals/features/icons/presentation/widgets/category_visuals.dart';
import 'package:spenticals/features/transactions/application/transactions_providers.dart';
import 'package:spenticals/features/transactions/data/transaction_failure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What [reportTransactionFailure] did, so a caller can close a sheet or leave a screen that no longer makes sense.
enum TransactionFailureOutcome {
  /// The group is gone for this user (selection reset to the personal group).
  groupGone,

  /// The transaction no longer exists (deleted by someone else); the list was refreshed.
  transactionGone,

  /// 409 stale version: the list was reloaded; the open sheet must close so the user sees fresh data.
  stale,

  /// 403: the role (or the owner of the row) does not allow it; groups and lists were reloaded.
  notAllowed,

  /// 409 about the category (archived, hidden): the category list was reloaded; the form stays open.
  categoryProblem,

  /// Anything else (400, network, 404 category): a message was shown; the form stays open.
  other,
}

/// Standard handling of a failed transaction call (same pattern as Groups, Categories and Plans):
/// - 404 `Group not found`: back to the personal group, "That group is no longer available to you.".
/// - 404 `Transaction not found`: refresh, "That transaction no longer exists. The list was refreshed.".
/// - 404 `Category not found`: categories reload, the server message is shown.
/// - 403: dialog "Not allowed" with the server message and "Your role may have changed."; groups reload.
/// - 409 stale version: lists reload, "Someone else changed this transaction. The list was reloaded, please try
///   again." (the server message is kept in the dialog).
/// - 409 category: dialog "This cannot be done yet" with the server message verbatim.
/// - anything else: the message in a SnackBar.
Future<TransactionFailureOutcome> reportTransactionFailure(
  BuildContext context,
  WidgetRef ref,
  Object error,
) async {
  if (!context.mounted) return TransactionFailureOutcome.other;
  if (error is TransactionNotFoundFailure) {
    if (error.isGroupMissing) {
      ref.read(selectedGroupIdProvider.notifier).select(null);
      ref.invalidate(groupsListProvider);
      refreshTransactions(ref);
      showGroupSnack(context, 'That group is no longer available to you.');
      return TransactionFailureOutcome.groupGone;
    }
    if (error.isTransactionMissing) {
      refreshTransactions(ref);
      showGroupSnack(context,
          'That transaction no longer exists. The list was refreshed.');
      return TransactionFailureOutcome.transactionGone;
    }
    if (error.isCategoryMissing) ref.invalidate(categoryListProvider);
    showGroupSnack(context, error.message);
    return TransactionFailureOutcome.other;
  }
  if (error is TransactionForbiddenFailure) {
    ref.invalidate(groupsListProvider);
    refreshTransactions(ref);
    await showGroupProblem(context,
        title: 'Not allowed',
        message: '${_sentence(error.message)} Your role may have changed.');
    return TransactionFailureOutcome.notAllowed;
  }
  if (error is TransactionConflictFailure) {
    if (error.isStale) {
      refreshTransactions(ref);
      await showGroupProblem(context,
          title: 'Changed by someone else',
          message:
              '${_sentence(error.message)} The list was reloaded with the latest version.');
      return TransactionFailureOutcome.stale;
    }
    ref.invalidate(categoryListProvider);
    await showGroupProblem(context,
        title: 'This cannot be done yet', message: error.message);
    return TransactionFailureOutcome.categoryProblem;
  }
  final message =
      error is TransactionFailure ? error.message : apiErrorMessage(error);
  showGroupSnack(context, message);
  return TransactionFailureOutcome.other;
}

/// Server messages carry no final full stop; add one so sentences can be joined.
String _sentence(String message) {
  final m = message.trim();
  return m.endsWith('.') || m.endsWith('!') || m.endsWith('?') ? m : '$m.';
}

/// Bottom sheet that lists the REAL categories of [groupId] (hidden and archived ones are not offered; both levels
/// are selectable). [type] null lists both types (the Activity filter). Returns the picked category or null.
Future<Category?> showCategoryPicker(
  BuildContext context, {
  required String groupId,
  required CategoryType? type,
  String? selectedId,
}) {
  return showModalBottomSheet<Category>(
    context: context,
    backgroundColor: context.bm.surfaceHigh,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => _CategoryPickerSheet(
        groupId: groupId, type: type, selectedId: selectedId),
  );
}

class _CategoryPickerSheet extends ConsumerWidget {
  const _CategoryPickerSheet({
    required this.groupId,
    required this.type,
    required this.selectedId,
  });

  final String groupId;
  final CategoryType? type;
  final String? selectedId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = CategoriesQuery(groupId: groupId, type: type);
    final async = ref.watch(categoryListProvider(query));
    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Semantics(
                header: true,
                child: Text('Category', style: context.bmText.pageTitle),
              ),
            ),
            Flexible(
              child: async.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => SizedBox(
                  height: 220,
                  child: BmErrorState(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(categoryListProvider(query)),
                  ),
                ),
                data: (list) {
                  if (list.categories.isEmpty) {
                    return const SizedBox(
                      height: 200,
                      child: BmEmptyState(
                        icon: Icons.category_rounded,
                        title: 'No categories',
                        message: 'Add categories from the Categories screen.',
                        muted: true,
                      ),
                    );
                  }
                  return ListView(
                    shrinkWrap: true,
                    children: <Widget>[
                      for (final c in list.categories) ...<Widget>[
                        _row(context, c, indent: false),
                        for (final k in c.children)
                          _row(context, k, indent: true),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Category c, {required bool indent}) {
    final selected = c.id == selectedId;
    return ListTile(
      contentPadding: EdgeInsets.only(left: indent ? 44 : 20, right: 20),
      leading: CategoryGlyph(icon: c.icon, color: c.color, size: 36),
      title: Text(c.name, style: TextStyle(color: context.bm.textPrimary)),
      subtitle: type == null
          ? Text(c.type.label,
              style: context.bmText.caption
                  .copyWith(color: context.bm.textSecondary))
          : null,
      trailing:
          selected ? Icon(Icons.check_rounded, color: context.bm.accent) : null,
      selected: selected,
      onTap: () => Navigator.of(context).pop(c),
    );
  }
}
