import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Role badge (Admin / Editor / Viewer).
class GroupRolePill extends StatelessWidget {
  const GroupRolePill(this.role, {super.key});

  final GroupRole role;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final color = switch (role) {
      GroupRole.admin => bm.accent,
      GroupRole.editor => bm.success,
      GroupRole.viewer => bm.tone(BmTone.blue),
    };
    return BmPill(label: role.label, color: color);
  }
}

/// Tinted letter tile for a group.
class GroupAvatar extends StatelessWidget {
  const GroupAvatar(this.group, {this.size = 44, super.key});

  final Group group;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = switch (group.type) {
      GroupType.personal => BmTone.brand,
      GroupType.family => BmTone.accent,
      GroupType.business => BmTone.amber,
    };
    return BmInitialAvatar(text: group.initial, tone: tone, size: size);
  }
}

/// Short message under the page (SnackBar on the app-level messenger, so it survives a navigation).
void showGroupSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Yes/no dialog. Returns true only on the confirm button.
Future<bool> confirmGroupAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// One-button dialog for a refusal the user must read (403, 409).
Future<void> showGroupProblem(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// The group is gone for this user (removed, deleted, left on another device): refresh the list, go back to it and
/// say why. The server answers 404 for all of those cases.
void leaveMissingGroup(BuildContext context, WidgetRef ref) {
  final messenger = ScaffoldMessenger.of(context);
  ref.invalidate(groupsListProvider);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(
        content: Text('That group is no longer available to you.')));
  context.go('/groups');
}

/// True for the 404 `Member not found` an ADMIN gets for a user who already left (the only 404 that is not "the
/// group is gone"). The API has no error codes, so this reads the message.
bool isMemberNotFound(Object error) =>
    error is GroupNotFoundFailure &&
    error.message.toLowerCase().contains('member');

/// Standard handling of a failed group action. 404 leaves the group (or, for a missing member, refreshes the
/// list), 403 and 409 are shown in a dialog with the server message, anything else in a SnackBar. [onRefresh] runs
/// after a 403 / member 404 so the screen reloads the current truth from the server.
Future<void> reportGroupFailure(
  BuildContext context,
  WidgetRef ref,
  Object error, {
  VoidCallback? onRefresh,
}) async {
  if (!context.mounted) return;
  if (error is GroupNotFoundFailure) {
    if (isMemberNotFound(error)) {
      onRefresh?.call();
      showGroupSnack(context, 'That member is no longer in this group.');
    } else {
      leaveMissingGroup(context, ref);
    }
    return;
  }
  if (error is GroupForbiddenFailure) {
    onRefresh?.call();
    await showGroupProblem(context,
        title: 'Not allowed',
        message: '${_sentence(error.message)} Your role may have changed.');
    return;
  }
  if (error is GroupConflictFailure) {
    await showGroupProblem(context,
        title: 'This cannot be done yet', message: error.message);
    return;
  }
  final message =
      error is GroupFailure ? error.message : apiErrorMessage(error);
  showGroupSnack(context, message);
}

/// Server messages carry no final full stop; add one so sentences can be joined.
String _sentence(String message) {
  final m = message.trim();
  return m.endsWith('.') || m.endsWith('!') || m.endsWith('?') ? m : '$m.';
}
