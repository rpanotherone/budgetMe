import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/network/api_error_message.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/investments/application/investments_providers.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';

/// Holdings the person keeps track of by hand.
class InvestmentsPage extends ConsumerWidget {
  const InvestmentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Investments', showBack: true),
          Expanded(
            child: AsyncValueView<Portfolio>(
              value: portfolio,
              onRetry: () => ref.invalidate(portfolioProvider),
              isEmpty: (p) => p.holdings.isEmpty,
              empty: BmEmptyState(
                title: 'No investments yet',
                message: 'Add what you hold and update its value when you like. Prices are not fetched.',
                icon: Icons.trending_up_rounded,
                actionLabel: 'Add investment',
                primaryAction: true,
                onAction: () => context.push('/investments/new'),
              ),
              data: (p) => ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  _Summary(portfolio: p),
                  const SizedBox(height: 12),
                  for (final h in p.holdings) ...<Widget>[
                    _HoldingCard(holding: h),
                    const SizedBox(height: 10),
                  ],
                  BmButton(
                    label: 'Add investment',
                    icon: Icons.add_rounded,
                    variant: BmButtonVariant.secondary,
                    onPressed: () => context.push('/investments/new'),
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

String _gain(int paise, double percent) =>
    '${paise < 0 ? '−' : '+'}${formatPaise(paise.abs())} (${percent.abs().toStringAsFixed(1)}%)';

class _Summary extends StatelessWidget {
  const _Summary({required this.portfolio});

  final Portfolio portfolio;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return BmCard(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Current value', style: TextStyle(color: bm.textSecondary, fontSize: 12)),
            Text(formatPaise(portfolio.currentPaise),
                style: TextStyle(color: bm.textPrimary, fontSize: 26, fontWeight: FontWeight.w900)),
            Text('Put in ${formatPaise(portfolio.investedPaise)}', style: TextStyle(color: bm.textSecondary)),
            Text(_gain(portfolio.gainPaise, portfolio.gainPercent),
                style: TextStyle(
                    color: portfolio.gainPaise < 0 ? bm.dangerText : bm.successText, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _HoldingCard extends ConsumerWidget {
  const _HoldingCard({required this.holding});

  final Holding holding;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(String groupId) action) async {
    try {
      final group = await ref.read(currentGroupProvider.future);
      await action(group.id);
      ref.invalidate(portfolioProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  Future<void> _update(BuildContext context, WidgetRef ref) async {
    final value = await showDialog<int>(context: context, builder: (c) => _ValueDialog(holding.currentPaise));
    if (value == null || !context.mounted) return;
    await _run(context, ref, (g) => ref.read(investmentsRepositoryProvider).updateValue(g, holding.id, value));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this investment?'),
        content: Text('"${holding.name}" is removed from your list.'),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _run(context, ref, (g) => ref.read(investmentsRepositoryProvider).delete(g, holding.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(holding.name, style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
          Text('${holding.type.label} · put in ${formatPaise(holding.investedPaise)}',
              style: TextStyle(color: bm.textTertiary, fontSize: 12)),
          const SizedBox(height: 6),
          Text(formatPaise(holding.currentPaise),
              style: TextStyle(color: bm.textPrimary, fontSize: 18, fontWeight: FontWeight.w800)),
          Text(_gain(holding.gainPaise, holding.gainPercent),
              style: TextStyle(color: holding.gainPaise < 0 ? bm.dangerText : bm.successText, fontSize: 12)),
          Wrap(
            alignment: WrapAlignment.end,
            children: <Widget>[
              TextButton(onPressed: () => _update(context, ref), child: const Text('Update value')),
              TextButton(
                  onPressed: () => _delete(context, ref),
                  child: Text('Remove', style: TextStyle(color: bm.dangerText))),
            ],
          ),
        ],
      ),
    );
  }
}

class _ValueDialog extends StatefulWidget {
  const _ValueDialog(this.current);

  final int current;

  @override
  State<_ValueDialog> createState() => _ValueDialogState();
}

class _ValueDialogState extends State<_ValueDialog> {
  late final _value = TextEditingController(text: paiseToInputText(widget.current));
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _save() {
    final paise = parsePaise(_value.text);
    if (paise == null || paise < 0) {
      setState(() => _error = 'Enter 0 or more');
      return;
    }
    Navigator.pop(context, paise);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Value now'),
        content: TextField(
          controller: _value,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Value', prefixText: '₹ ', errorText: _error),
          onSubmitted: (_) => _save(),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}
