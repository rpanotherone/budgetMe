import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/validation/validators.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/inputs/bm_text_field.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_flows.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// One group: name, my role, invite code (ADMIN only, with copy and rotate), a link to the members, leave and
/// delete. Actions show only when the role allows them; the server stays the source of truth, so a 403 or 404
/// from any call is handled too (404 sends the user back to the list).
class GroupDetailPage extends ConsumerStatefulWidget {
  const GroupDetailPage({required this.groupId, super.key});

  final String groupId;

  @override
  ConsumerState<GroupDetailPage> createState() => _GroupDetailPageState();
}

class _GroupDetailPageState extends ConsumerState<GroupDetailPage> {
  bool _busy = false;
  bool _gone = false;

  String get _id => widget.groupId;

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/groups');
    }
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (mounted) showGroupSnack(context, message);
  }

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) showGroupSnack(context, 'Invite code copied.');
  }

  Future<void> _rotate(Group group) => _guard(() async {
        final ok = await confirmGroupAction(
          context,
          title: 'Get a new invite code?',
          message: 'The current code stops working at once. People who '
              'already joined stay in the group.',
          confirmLabel: 'New code',
        );
        if (!ok || !mounted) return;
        try {
          await ref.read(groupsRepositoryProvider).rotateInvite(group.id);
          ref.invalidate(groupDetailProvider(group.id));
          if (mounted) showGroupSnack(context, 'New invite code created.');
        } catch (error) {
          if (!mounted) return;
          await reportGroupFailure(context, ref, error,
              onRefresh: () => ref.invalidate(groupDetailProvider(group.id)));
        }
      });

  Future<void> _rename(Group group) => _guard(() async {
        final name = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(initial: group.name),
        );
        if (name == null || name == group.name || !mounted) return;
        try {
          await ref.read(groupsRepositoryProvider).rename(group.id, name);
          ref.invalidate(groupDetailProvider(group.id));
          ref.invalidate(groupsListProvider);
          if (mounted) showGroupSnack(context, 'Group renamed.');
        } catch (error) {
          if (!mounted) return;
          await reportGroupFailure(context, ref, error,
              onRefresh: () => ref.invalidate(groupDetailProvider(group.id)));
        }
      });

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(groupDetailProvider(_id));
    ref.listen<AsyncValue<Group>>(groupDetailProvider(_id), (prev, next) {
      // 404: removed from the group, deleted, or never a member. Back to the list with a message.
      if (!_gone && next.hasError && next.error is GroupNotFoundFailure) {
        _gone = true;
        leaveMissingGroup(context, ref);
      }
    });
    final group = detail.valueOrNull;
    return BmPage(
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: group?.name ?? 'Group',
            subtitle: group == null ? null : 'Group',
            showBack: true,
            onBack: _back,
            actions: <Widget>[
              if (group != null && group.canRename)
                BmIconAction(
                  icon: Icons.edit_rounded,
                  tooltip: 'Rename group',
                  onPressed: _busy ? null : () => _rename(group),
                ),
            ],
          ),
          Expanded(
            child: detail.when(
              skipError: true,
              loading: () => const BmLoading(rows: 3, label: 'Loading group'),
              error: (error, _) => error is GroupNotFoundFailure
                  ? const BmLoading(rows: 3, label: 'Leaving group')
                  : BmErrorState(
                      message: apiErrorMessage(error),
                      onRetry: () => ref.invalidate(groupDetailProvider(_id)),
                    ),
              data: (g) => RefreshIndicator(
                onRefresh: () async {
                  try {
                    ref.invalidate(groupDetailProvider(_id));
                    await ref.read(groupDetailProvider(_id).future);
                  } catch (error) {
                    if (error is! GroupNotFoundFailure) {
                      _toast(apiErrorMessage(error));
                    }
                  }
                },
                child: _DetailBody(
                  group: g,
                  busy: _busy,
                  onCopy: _copy,
                  onRotate: () => _rotate(g),
                  onLeave: () => _guard(() async {
                    await leaveGroupFlow(context, ref, g);
                  }),
                  onDelete: () => _guard(() async {
                    await deleteGroupFlow(context, ref, g);
                  }),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.group,
    required this.busy,
    required this.onCopy,
    required this.onRotate,
    required this.onLeave,
    required this.onDelete,
  });

  final Group group;
  final bool busy;
  final Future<void> Function(String code) onCopy;
  final VoidCallback onRotate;
  final VoidCallback onLeave;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        BmCard(
          child: Row(
            children: <Widget>[
              GroupAvatar(group, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.name,
                        style: TextStyle(
                            color: bm.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w900)),
                    Text(
                        group.isPersonal
                            ? 'Personal group | only you'
                            : '${group.type.label} | ${group.memberCountLabel}',
                        style: context.bmText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GroupRolePill(group.myRole),
            ],
          ),
        ),
        if (group.isPersonal) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'This is your own space. It cannot be shared, left or deleted, '
            'but you can rename it.',
            style: context.bmText.caption,
          ),
        ],
        if (group.canSeeInvite) ...<Widget>[
          const MasterSectionLabel('Invite code'),
          _InviteCard(
            code: group.inviteCode!,
            busy: busy,
            onCopy: () => onCopy(group.inviteCode!),
            onRotate: onRotate,
          ),
        ],
        const MasterSectionLabel('People'),
        BmCard(
          child: BmTap(
            label: 'Members, ${group.memberCountLabel}',
            onTap: () => context.push('/groups/${group.id}/members'),
            child: Row(
              children: <Widget>[
                Icon(Icons.people_alt_rounded, color: bm.accentText),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Members',
                          style: TextStyle(
                              color: bm.textPrimary,
                              fontWeight: FontWeight.w800)),
                      Text(group.memberCountLabel,
                          style: context.bmText.caption),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: bm.textTertiary),
              ],
            ),
          ),
        ),
        // Splits are kept on the server and need other people.
        if (!group.isPersonal) ...<Widget>[
          const MasterSectionLabel('Money'),
          BmCard(
            child: BmTap(
              label: 'Shared expenses, who owes whom',
              onTap: () => context.push('/groups/${group.id}/splits'),
              child: Row(
                children: <Widget>[
                  Icon(Icons.call_split_rounded, color: bm.accentText),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Shared expenses',
                            style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
                        Text('Split bills and see who owes whom', style: context.bmText.caption),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: bm.textTertiary),
                ],
              ),
            ),
          ),
        ],
        if (group.canLeave || group.canDelete) ...<Widget>[
          const MasterSectionLabel('Manage'),
          if (group.canLeave)
            BmButton(
              label: 'Leave group',
              icon: Icons.logout_rounded,
              variant: BmButtonVariant.secondary,
              onPressed: busy ? null : onLeave,
            ),
          if (group.canLeave && group.canDelete) const SizedBox(height: 10),
          if (group.canDelete)
            BmButton(
              label: 'Delete group',
              icon: Icons.delete_outline_rounded,
              variant: BmButtonVariant.danger,
              onPressed: busy ? null : onDelete,
            ),
        ],
      ],
    );
  }
}

class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.code,
    required this.busy,
    required this.onCopy,
    required this.onRotate,
  });

  final String code;
  final bool busy;
  final VoidCallback onCopy;
  final VoidCallback onRotate;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            label: 'Invite code $code',
            excludeSemantics: true,
            child: SizedBox(
              width: double.infinity,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: bm.field,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: bm.border),
                ),
                child: SelectableText(
                  code,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: bm.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Share this code. People who join become Viewers; you can change '
            'their role later.',
            style: context.bmText.caption,
          ),
          const SizedBox(height: 12),
          BmButton(
            label: 'Copy code',
            icon: Icons.copy_rounded,
            onPressed: busy ? null : onCopy,
          ),
          const SizedBox(height: 8),
          BmButton(
            label: 'New code',
            icon: Icons.refresh_rounded,
            variant: BmButtonVariant.secondary,
            onPressed: busy ? null : onRotate,
          ),
        ],
      ),
    );
  }
}

/// Rename dialog with the same name rules as creating a group. Pops the trimmed name, or null on cancel.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    final error = validateGroupName(_c.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_c.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename group'),
      content: SingleChildScrollView(
        child: BmTextField(
          controller: _c,
          label: 'Group name',
          hint: 'Group name',
          errorText: _error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
