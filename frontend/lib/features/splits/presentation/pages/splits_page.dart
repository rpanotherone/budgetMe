import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/splits/application/splits_providers.dart';
import 'package:spenticals/features/splits/data/splits_repository.dart';

/// Shared expenses of one group: who owes whom, the splits and the payments made to even out.
class SplitsPage extends ConsumerWidget {
  const SplitsPage({required this.groupId, super.key});

  final String groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(splitsProvider(groupId));
    // Viewers only read; the server refuses their writes anyway.
    final canWrite = ref.watch(groupDetailProvider(groupId)).valueOrNull?.myRole.canWrite ?? false;
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Shared expenses', showBack: true),
          Expanded(
            child: AsyncValueView<SplitOverview>(
              value: overview,
              onRetry: () => ref.invalidate(splitsProvider(groupId)),
              isEmpty: (o) => o.splits.isEmpty && o.settlements.isEmpty,
              empty: BmEmptyState(
                title: 'Nothing shared yet',
                message: canWrite
                    ? 'Add a bill someone paid for the group to see who owes whom.'
                    : 'Bills the group shares will show here.',
                icon: Icons.call_split_rounded,
                actionLabel: canWrite ? 'Split an expense' : null,
                primaryAction: true,
                onAction: canWrite ? () => context.push('/groups/$groupId/splits/new') : null,
              ),
              data: (o) => _Body(groupId: groupId, overview: o, canWrite: canWrite),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.groupId, required this.overview, required this.canWrite});

  final String groupId;
  final SplitOverview overview;
  final bool canWrite;

  Future<void> _confirm(BuildContext context, WidgetRef ref,
      {required String title, required String message, required String action, required Future<void> Function() run}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await run();
      ref.invalidate(splitsProvider(groupId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    final me = ref.watch(currentUserIdProvider);
    String name(SplitPerson p) => p.userId == me ? 'You' : p.name;
    final repo = ref.read(splitsRepositoryProvider);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const MasterSectionLabel('Balances'),
        BmCard(
          child: Column(
            children: <Widget>[
              for (final b in overview.balances)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: MergeSemantics(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                            child: Text('${name(b.person)}${b.member ? '' : ' (left)'}',
                                style: TextStyle(color: bm.textPrimary))),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            b.paise == 0
                                ? 'settled'
                                : '${b.paise > 0 ? 'gets back' : 'owes'} ${formatPaise(b.paise.abs())}',
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: b.paise == 0
                                    ? bm.textTertiary
                                    : b.paise > 0
                                        ? bm.successText
                                        : bm.dangerText),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (overview.transfers.isNotEmpty) ...<Widget>[
          const MasterSectionLabel('Settle up'),
          for (final t in overview.transfers) ...<Widget>[
            BmCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('${name(t.from)} → ${name(t.to)}: ${formatPaise(t.paise)}',
                      style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
                  if (canWrite)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => _confirm(context, ref,
                            title: 'Record this payment?',
                            message:
                                '${t.from.name} paid ${t.to.name} ${formatPaise(t.paise)}. The app does not move any money.',
                            action: 'Record',
                            run: () => repo.settle(groupId,
                                from: t.from.userId,
                                to: t.to.userId,
                                paise: t.paise,
                                date: ref.read(clockProvider)())),
                        child: const Text('Mark as paid'),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
        if (canWrite) ...<Widget>[
          const SizedBox(height: 8),
          BmButton(
            label: 'Split an expense',
            icon: Icons.add_rounded,
            onPressed: () => context.push('/groups/$groupId/splits/new'),
          ),
        ],
        if (overview.splits.isNotEmpty) const MasterSectionLabel('Bills'),
        for (final s in overview.splits) ...<Widget>[
          BmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(s.description, style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
                Text('${formatPaise(s.paise)} paid by ${name(s.paidBy)} · ${dayMonthYear(s.date)}',
                    style: context.bmText.caption),
                const SizedBox(height: 4),
                Text(s.shares.map((x) => '${name(x.person)} ${formatPaise(x.paise)}').join(', '),
                    style: TextStyle(color: bm.textSecondary, fontSize: 12)),
                if (s.canDelete)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _confirm(context, ref,
                          title: 'Delete this bill?',
                          message: '"${s.description}" is removed and the balances change.',
                          action: 'Delete',
                          run: () => repo.delete(groupId, s.id)),
                      child: Text('Delete', style: TextStyle(color: bm.dangerText)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (overview.settlements.isNotEmpty) const MasterSectionLabel('Payments'),
        for (final p in overview.settlements) ...<Widget>[
          BmCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('${name(p.from)} paid ${name(p.to)} ${formatPaise(p.paise)}',
                    style: TextStyle(color: bm.textPrimary)),
                Text(dayMonthYear(p.date), style: context.bmText.caption),
                if (p.canDelete)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => _confirm(context, ref,
                          title: 'Remove this payment?',
                          message: 'The balances go back to what they were.',
                          action: 'Remove',
                          run: () => repo.deleteSettlement(groupId, p.id)),
                      child: Text('Remove', style: TextStyle(color: bm.dangerText)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}
