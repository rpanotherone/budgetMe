import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_choice.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_failure.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/data/groups_repository.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_flows.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Members of a group with their roles. An ADMIN of a shared group can change a role or remove a member; everyone
/// can leave (except from the personal group). The last-admin 409 is shown with the server message.
class GroupMembersPage extends ConsumerStatefulWidget {
  const GroupMembersPage({required this.groupId, super.key});

  final String groupId;

  @override
  ConsumerState<GroupMembersPage> createState() => _GroupMembersPageState();
}

class _GroupMembersPageState extends ConsumerState<GroupMembersPage> {
  bool _busy = false;
  bool _gone = false;

  String get _id => widget.groupId;

  void _reload() {
    ref.invalidate(groupMembersProvider(_id));
    ref.invalidate(groupDetailProvider(_id));
    ref.invalidate(groupsListProvider);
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

  Future<void> _manage(Group group, GroupMember member, bool isMe) async {
    final choice = await showBmSheet<_MemberAction>(
      context,
      title: member.shownName,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (final role in GroupRole.values)
            if (role != member.role)
              _SheetOption(
                label: 'Make ${role.label}',
                icon: Icons.badge_outlined,
                onTap: () => Navigator.of(ctx).pop(_MemberAction.role(role)),
              ),
          if (!isMe)
            _SheetOption(
              label: 'Remove from group',
              icon: Icons.person_remove_rounded,
              danger: true,
              onTap: () => Navigator.of(ctx).pop(const _MemberAction.remove()),
            ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    await _guard(() async {
      if (choice.role != null) {
        await _changeRole(group, member, choice.role!);
      } else {
        await _remove(group, member);
      }
    });
  }

  Future<void> _changeRole(
      Group group, GroupMember member, GroupRole role) async {
    try {
      await ref
          .read(groupsRepositoryProvider)
          .changeRole(group.id, member.userId, role);
      _reload();
      if (mounted) {
        showGroupSnack(
            context, '${member.shownName} is now ${role.label.toLowerCase()}.');
      }
    } catch (error) {
      if (!mounted) return;
      await reportGroupFailure(context, ref, error, onRefresh: _reload);
    }
  }

  Future<void> _remove(Group group, GroupMember member) async {
    final ok = await confirmGroupAction(
      context,
      title: 'Remove ${member.shownName}?',
      message: 'They lose access to ${group.name} at once. They can join '
          'again with a valid invite code.',
      confirmLabel: 'Remove',
    );
    if (!ok || !mounted) return;
    try {
      await ref
          .read(groupsRepositoryProvider)
          .removeMember(group.id, member.userId);
      _reload();
      if (mounted) {
        showGroupSnack(context, '${member.shownName} was removed.');
      }
    } catch (error) {
      if (!mounted) return;
      await reportGroupFailure(context, ref, error, onRefresh: _reload);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(groupDetailProvider(_id));
    final members = ref.watch(groupMembersProvider(_id));
    ref.listen<AsyncValue<Object?>>(groupMembersProvider(_id), (prev, next) {
      if (!_gone && next.hasError && next.error is GroupNotFoundFailure) {
        _gone = true;
        leaveMissingGroup(context, ref);
      }
    });
    final group = detail.valueOrNull;
    final me = ref.watch(currentUserIdProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: 'Members',
            subtitle: group?.name,
            showBack: true,
            onBack: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/groups/$_id');
              }
            },
          ),
          Expanded(
            child: _body(group, detail, members, me),
          ),
        ],
      ),
    );
  }

  Widget _body(Group? group, AsyncValue<Group> detail,
      AsyncValue<List<GroupMember>> members, String? me) {
    final failure = members.error ?? detail.error;
    if (group == null || !members.hasValue) {
      if (failure != null) {
        return failure is GroupNotFoundFailure
            ? const BmLoading(rows: 3, label: 'Leaving group')
            : BmErrorState(message: apiErrorMessage(failure), onRetry: _reload);
      }
      return const BmLoading(label: 'Loading members');
    }
    final list = members.requireValue;
    if (list.isEmpty) {
      return const BmEmptyState(
          title: 'No members to show', icon: Icons.people_alt_rounded);
    }
    final now = ref.read(clockProvider)();
    return RefreshIndicator(
      onRefresh: () async {
        try {
          ref.invalidate(groupDetailProvider(_id));
          ref.invalidate(groupMembersProvider(_id));
          await ref.read(groupMembersProvider(_id).future);
        } catch (error) {
          if (mounted && error is! GroupNotFoundFailure) {
            showGroupSnack(context, apiErrorMessage(error));
          }
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          BmCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: <Widget>[
                for (var i = 0; i < list.length; i++)
                  _MemberRow(
                    member: list[i],
                    isMe: list[i].userId == me,
                    now: now,
                    last: i == list.length - 1,
                    // Role changes and removal are ADMIN-only and never for the personal group.
                    onManage: group.canManageMembers && !_busy
                        ? () => _manage(group, list[i], list[i].userId == me)
                        : null,
                  ),
              ],
            ),
          ),
          if (group.isPersonal) ...<Widget>[
            const SizedBox(height: 10),
            Text('Your personal group has only you in it.',
                style: context.bmText.caption),
          ] else if (!group.iAmAdmin) ...<Widget>[
            const SizedBox(height: 10),
            Text('Only an admin can change roles or remove people.',
                style: context.bmText.caption),
          ],
          if (group.canLeave) ...<Widget>[
            const SizedBox(height: 20),
            BmButton(
              label: 'Leave group',
              icon: Icons.logout_rounded,
              variant: BmButtonVariant.secondary,
              onPressed: _busy
                  ? null
                  : () => _guard(() async {
                        await leaveGroupFlow(context, ref, group);
                      }),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.member,
    required this.isMe,
    required this.now,
    required this.last,
    required this.onManage,
  });

  final GroupMember member;
  final bool isMe;
  final DateTime now;
  final bool last;
  final VoidCallback? onManage;

  static String _joined(DateTime at, DateTime now) {
    final day = relativeDayLabel(at, now);
    final recent = day == 'Today' || day == 'Yesterday';
    return 'Joined ${recent ? day.toLowerCase() : day}';
  }

  String get _subtitle {
    final parts = <String>[
      if (isMe) 'You',
      if (member.email != null) member.email!,
      if (member.joinedAt != null) _joined(member.joinedAt!.toLocal(), now),
    ];
    return parts.join(' | ');
  }

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: bm.border)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: MergeSemantics(
                  child: Row(
                    children: <Widget>[
                      BmInitialAvatar(
                          text: member.initial,
                          tone: switch (member.role) {
                            GroupRole.admin => BmTone.accent,
                            GroupRole.editor => BmTone.success,
                            GroupRole.viewer => BmTone.blue,
                          },
                          size: 38),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(member.shownName,
                                style: TextStyle(
                                    color: bm.textPrimary,
                                    fontWeight: FontWeight.w800)),
                            if (_subtitle.isNotEmpty)
                              Text(_subtitle, style: context.bmText.caption),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GroupRolePill(member.role),
                    ],
                  ),
                ),
              ),
              if (onManage != null)
                BmIconAction(
                  icon: Icons.more_vert_rounded,
                  tooltip: 'Manage ${member.shownName}',
                  onPressed: onManage,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MemberAction {
  const _MemberAction.role(GroupRole this.role);
  const _MemberAction.remove() : role = null;

  /// Null means remove.
  final GroupRole? role;
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.label,
    required this.icon,
    required this.onTap,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final color = danger ? bm.dangerText : bm.textPrimary;
    return BmTap(
      label: label,
      onTap: onTap,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: <Widget>[
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 14)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
