import 'package:flutter/material.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Leave [group] after a confirmation. Used by the detail and members screens. Returns true when the user left.
/// A last-admin 409 is shown in a dialog with the server message.
Future<bool> leaveGroupFlow(
    BuildContext context, WidgetRef ref, Group group) async {
  final ok = await confirmGroupAction(
    context,
    title: 'Leave ${group.name}?',
    message: 'You will lose access to this group. You can join again with a '
        'new invite code.',
    confirmLabel: 'Leave group',
  );
  if (!ok || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(groupsRepositoryProvider).leave(group.id);
  } catch (error) {
    if (context.mounted) {
      await reportGroupFailure(context, ref, error,
          onRefresh: () => ref.invalidate(groupDetailProvider(group.id)));
    }
    return false;
  }
  ref.invalidate(groupsListProvider);
  if (!context.mounted) return true;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('You left ${group.name}.')));
  context.go('/groups');
  return true;
}

/// Delete (archive) [group] after a confirmation. ADMIN only; the caller hides the button otherwise.
Future<bool> deleteGroupFlow(
    BuildContext context, WidgetRef ref, Group group) async {
  final ok = await confirmGroupAction(
    context,
    title: 'Delete ${group.name}?',
    message: 'The group disappears for everyone in it. This cannot be undone '
        'from the app.',
    confirmLabel: 'Delete group',
  );
  if (!ok || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await ref.read(groupsRepositoryProvider).delete(group.id);
  } catch (error) {
    if (context.mounted) {
      await reportGroupFailure(context, ref, error,
          onRefresh: () => ref.invalidate(groupDetailProvider(group.id)));
    }
    return false;
  }
  ref.invalidate(groupsListProvider);
  if (!context.mounted) return true;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('${group.name} was deleted.')));
  context.go('/groups');
  return true;
}
