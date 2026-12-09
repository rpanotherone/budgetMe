import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/rules/application/rules_providers.dart';
import 'package:spenticals/features/rules/data/rules_repository.dart';

/// IF / THEN rules: a word in the note picks the category, a large expense raises a notice.
class RulesPage extends ConsumerWidget {
  const RulesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(rulesProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Rules', showBack: true),
          Expanded(
            child: AsyncValueView<List<SpendingRule>>(
              value: rules,
              onRetry: () => ref.invalidate(rulesProvider),
              isEmpty: (list) => list.isEmpty,
              empty: BmEmptyState(
                title: 'No rules yet',
                message: 'Let a word in the note pick the category, or be told about large expenses.',
                icon: Icons.rule_rounded,
                actionLabel: 'Add rule',
                primaryAction: true,
                onAction: () => context.push('/rules/new'),
              ),
              data: (list) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Text('Rules help while you add a transaction and in Notifications.', style: context.bmText.body),
                  const SizedBox(height: 12),
                  for (final r in list) ...<Widget>[
                    _RuleCard(rule: r),
                    const SizedBox(height: 10),
                  ],
                  BmButton(
                    label: 'Add rule',
                    icon: Icons.add_rounded,
                    variant: BmButtonVariant.secondary,
                    onPressed: () => context.push('/rules/new'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleCard extends ConsumerWidget {
  const _RuleCard({required this.rule});

  final SpendingRule rule;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this rule?'),
        content: const Text('Transactions you already saved stay as they are.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final group = await ref.read(currentGroupProvider.future);
      await ref.read(rulesRepositoryProvider).delete(group.id, rule.id);
      ref.invalidate(rulesProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    final keyword = rule.kind == RuleKind.keyword;
    TextSpan kw(String t) =>
        TextSpan(text: '$t ', style: TextStyle(color: bm.accentText, fontWeight: FontWeight.w800));
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(keyword ? '${rule.keyword} → ${rule.categoryName}' : 'Large expense',
              style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: TextStyle(color: bm.textSecondary, fontSize: 13),
              children: <InlineSpan>[
                kw('IF'),
                TextSpan(
                    text: keyword
                        ? 'the note contains "${rule.keyword}"  '
                        : 'an expense is over ${formatPaise(rule.amountPaise!)}  '),
                kw('THEN'),
                TextSpan(text: keyword ? 'suggest ${rule.categoryName}' : 'show it in Notifications'),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
                onPressed: () => _delete(context, ref),
                child: Text('Remove', style: TextStyle(color: bm.dangerText))),
          ),
        ],
      ),
    );
  }
}
