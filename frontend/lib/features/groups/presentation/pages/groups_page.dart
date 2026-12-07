import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/groups/data/group_models.dart';
import 'package:spenticals/features/groups/presentation/widgets/group_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// My groups (design/v2/Groups): one card per group with role badge and member count, the personal group marked,
/// pull to refresh, create (+) and join-by-code entry points.
class GroupsPage extends ConsumerWidget {
  const GroupsPage({super.key});

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    try {
      ref.invalidate(groupsListProvider);
      await ref.read(groupsListProvider.future);
    } catch (error) {
      if (context.mounted) showGroupSnack(context, apiErrorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsListProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: 'Groups',
            showBack: true,
            actions: <Widget>[
              BmIconAction(
                icon: Icons.add_rounded,
                tooltip: 'Create group',
                onPressed: () => context.push('/groups/new'),
              ),
            ],
          ),
          Expanded(
            child: groups.when(
              skipError: true,
              loading: () => const BmLoading(label: 'Loading groups'),
              error: (error, _) => BmErrorState(
                message: apiErrorMessage(error),
                onRetry: () => ref.invalidate(groupsListProvider),
              ),
              data: (list) => RefreshIndicator(
                onRefresh: () => _refresh(context, ref),
                child: list.isEmpty
                    ? const _EmptyGroups()
                    : _GroupList(groups: list),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupList extends StatelessWidget {
  const _GroupList({required this.groups});

  final List<Group> groups;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const MasterSectionLabel('My groups'),
        for (final g in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _GroupCard(group: g),
          ),
        const _JoinCard(),
        const MasterSectionLabel('Split expense'),
        const _SplitExpenseCard(),
      ],
    );
  }
}

class _EmptyGroups extends StatelessWidget {
  const _EmptyGroups();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight - 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              BmEmptyState(
                icon: Icons.groups_rounded,
                title: 'No groups yet',
                message: 'Create a group for your family or business, or join '
                    'one with an invite code.',
                actionLabel: 'Create group',
                primaryAction: true,
                onAction: () => context.push('/groups/new'),
              ),
              const _JoinCard(),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final Group group;

  @override
  Widget build(BuildContext context) {
    final subtitle = group.isPersonal
        ? 'Personal group | only you'
        : '${group.memberCountLabel} | ${group.type.label}';
    return BmTap(
      label: '${group.name}, $subtitle, ${group.myRole.label}',
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/groups/${group.id}'),
      child: SizedBox(
        width: double.infinity,
        child: BmCard(
          child: Row(
            children: <Widget>[
              GroupAvatar(group),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.name,
                        style: TextStyle(
                            color: context.bm.textPrimary,
                            fontWeight: FontWeight.w900)),
                    Text(subtitle, style: context.bmText.caption),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GroupRolePill(group.myRole),
            ],
          ),
        ),
      ),
    );
  }
}

class _JoinCard extends StatelessWidget {
  const _JoinCard();

  @override
  Widget build(BuildContext context) {
    return BmTap(
      label: 'Join a group with a code',
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/groups/join'),
      child: SizedBox(
        width: double.infinity,
        child: BmCard(
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 18,
                backgroundColor: context.bm.field,
                child: Icon(Icons.vpn_key_rounded,
                    color: context.bm.accentText, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Join with a code',
                        style: TextStyle(
                            color: context.bm.accentText,
                            fontWeight: FontWeight.w800)),
                    Text('Got an invite code? Enter it to join a group.',
                        style: context.bmText.caption),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.bm.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entry to the split screen. Splits run on mock data until their module is built (not backed by the groups API).
class _SplitExpenseCard extends StatelessWidget {
  const _SplitExpenseCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Share a bill', style: context.bmText.sectionTitle),
          const SizedBox(height: 4),
          Text('Share a bill equally with the people in a group.',
              style: context.bmText.body),
          const SizedBox(height: 12),
          BmButton(
              label: 'Split an expense',
              icon: Icons.call_split_rounded,
              onPressed: () => context.push('/group-split')),
        ],
      ),
    );
  }
}
