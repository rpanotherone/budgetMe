import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/categories/data/category_models.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/recurring/application/recurring_providers.dart';
import 'package:spenticals/features/recurring/data/recurring_models.dart';
import 'package:spenticals/features/recurring/data/recurring_repository.dart';

const List<String> _months = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _day(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Recurring entries: the app adds each one to Activity when it comes due.
class RecurringPage extends ConsumerWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(recurringRulesProvider);
    return BmPage(
      bottomNavigationBar: const BmBottomNav(),
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Recurring'),
          Expanded(
            child: AsyncValueView<List<RecurringRule>>(
              value: rules,
              onRetry: () => ref.invalidate(recurringRulesProvider),
              isEmpty: (list) => list.isEmpty,
              empty: BmEmptyState(
                title: 'Nothing repeats yet',
                message: 'Rent, salary, a subscription: add it once and it is recorded for you every time.',
                icon: Icons.event_repeat_rounded,
                actionLabel: 'Add recurring item',
                primaryAction: true,
                onAction: () => context.push('/recurring/new'),
              ),
              data: (list) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  BmCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      children: <Widget>[
                        for (var i = 0; i < list.length; i++)
                          _RuleRow(rule: list[i], last: i == list.length - 1),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  BmButton(
                    label: 'Add recurring item',
                    icon: Icons.add_rounded,
                    variant: BmButtonVariant.secondary,
                    onPressed: () => context.push('/recurring/new'),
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

class _RuleRow extends ConsumerWidget {
  const _RuleRow({required this.rule, required this.last});

  final RecurringRule rule;
  final bool last;

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Stop this recurring item?'),
        content: Text('"${rule.title}" will not be added again. Entries already in Activity stay.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Stop')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final group = await ref.read(currentGroupProvider.future);
      await ref.read(recurringRepositoryProvider).delete(group.id, rule.id);
      ref.invalidate(recurringRulesProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    final today = ref.watch(clockProvider)();
    final next = rule.next(today);
    final income = rule.type == CategoryType.income;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: bm.border)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(rule.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w700)),
                Text(
                  '${rule.frequency.label} · ${next == null ? 'Ended' : 'Next ${_day(next)}'}',
                  style: TextStyle(color: bm.textTertiary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('${income ? '+' : ''}${formatPaise(rule.amountPaise)}',
              style: TextStyle(color: income ? bm.accent : bm.textPrimary, fontWeight: FontWeight.w800)),
          IconButton(
            tooltip: 'Stop ${rule.title}',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => _stop(context, ref),
          ),
        ],
      ),
    );
  }
}
