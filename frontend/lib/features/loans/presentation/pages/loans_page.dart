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
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/groups/application/groups_providers.dart';
import 'package:spenticals/features/loans/application/loans_providers.dart';
import 'package:spenticals/features/loans/data/loan_models.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';

/// Money borrowed and lent: what is still owed, repayments, and what is overdue.
class LoansPage extends ConsumerWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(loansProvider);
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Loans', showBack: true),
          Expanded(
            child: AsyncValueView<List<Loan>>(
              value: loans,
              onRetry: () => ref.invalidate(loansProvider),
              isEmpty: (l) => l.isEmpty,
              empty: BmEmptyState(
                title: 'No loans yet',
                message: 'Track money you borrowed or lent, and every repayment.',
                icon: Icons.account_balance_rounded,
                actionLabel: 'Add loan',
                primaryAction: true,
                onAction: () => context.push('/loans/new'),
              ),
              data: (list) {
                final totals = LoanTotals.of(list);
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    _Totals(totals: totals),
                    const SizedBox(height: 12),
                    for (final loan in list) ...<Widget>[
                      _LoanCard(loan: loan),
                      const SizedBox(height: 10),
                    ],
                    BmButton(
                      label: 'Add loan',
                      icon: Icons.add_rounded,
                      variant: BmButtonVariant.secondary,
                      onPressed: () => context.push('/loans/new'),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.totals});

  final LoanTotals totals;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    Widget line(String label, int paise, Color color) => MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: <Widget>[
                Expanded(child: Text(label, style: TextStyle(color: bm.textSecondary))),
                Text(formatPaise(paise), style: TextStyle(color: color, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        );
    return BmCard(
      child: Column(
        children: <Widget>[
          line('I owe', totals.iOwePaise, bm.dangerText),
          line('Owed to me', totals.owedToMePaise, bm.successText),
          if (totals.emiPaise > 0) line('Monthly instalments', totals.emiPaise, bm.textPrimary),
        ],
      ),
    );
  }
}

class _LoanCard extends ConsumerWidget {
  const _LoanCard({required this.loan});

  final Loan loan;

  Future<void> _run(BuildContext context, WidgetRef ref, Future<void> Function(String groupId) action) async {
    try {
      final group = await ref.read(currentGroupProvider.future);
      await action(group.id);
      ref.invalidate(loansProvider);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(apiErrorMessage(e))));
      }
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
          ],
        ),
      ) ==
      true;

  Future<void> _repay(BuildContext context, WidgetRef ref) async {
    final amount = await showDialog<int>(
        context: context, builder: (c) => _RepaymentDialog(max: loan.outstandingPaise));
    if (amount == null || !context.mounted) return;
    await _run(
        context,
        ref,
        (g) => ref
            .read(loansRepositoryProvider)
            .addPayment(g, loan.id, amountPaise: amount, paidOn: ref.read(clockProvider)()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bm = context.bm;
    final today = ref.watch(clockProvider)();
    final lent = loan.direction == LoanDirection.lent;
    final status = loan.settled
        ? 'Settled'
        : loan.isOverdue(today)
            ? 'Overdue'
            : lent
                ? 'Owed to me'
                : 'I owe';
    String day(DateTime d) => '${d.day}/${d.month}/${d.year}';
    return BmCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        shape: const Border(),
        title: Text(loan.name, style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('$status · ${formatPaise(loan.outstandingPaise)} of ${formatPaise(loan.principalPaise)} left',
                style: TextStyle(
                    color: loan.isOverdue(today) ? bm.dangerText : bm.textSecondary, fontSize: 12)),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: loan.progress, semanticsLabel: 'Repaid'),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            <String>[
              'Since ${day(loan.startDate)}',
              if (loan.dueDate != null) 'due ${day(loan.dueDate!)}',
              if (loan.emiPaise != null) '${formatPaise(loan.emiPaise!)} a month',
              if (loan.interestRate != null) '${loan.interestRate}% interest (for reference)',
            ].join(' · '),
            style: TextStyle(color: bm.textTertiary, fontSize: 12),
          ),
          if (loan.note != null) Text(loan.note!, style: TextStyle(color: bm.textSecondary, fontSize: 12)),
          for (final p in loan.payments)
            Row(
              children: <Widget>[
                Expanded(child: Text('Repaid ${day(p.paidOn)}', style: TextStyle(color: bm.textSecondary))),
                Text(formatPaise(p.amountPaise), style: TextStyle(color: bm.textPrimary)),
                IconButton(
                  tooltip: 'Delete repayment of ${formatPaise(p.amountPaise)}',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () async {
                    if (await _confirm(context, 'Delete this repayment?', 'The balance goes back up.') &&
                        context.mounted) {
                      await _run(context, ref,
                          (g) => ref.read(loansRepositoryProvider).deletePayment(g, loan.id, p.id));
                    }
                  },
                ),
              ],
            ),
          const SizedBox(height: 8),
          if (!loan.settled) BmButton(label: 'Add repayment', onPressed: () => _repay(context, ref)),
          TextButton(
            onPressed: () async {
              if (await _confirm(context, 'Delete this loan?', '"${loan.name}" and its repayments are removed.') &&
                  context.mounted) {
                await _run(context, ref, (g) => ref.read(loansRepositoryProvider).delete(g, loan.id));
              }
            },
            child: Text('Delete loan', style: TextStyle(color: bm.dangerText)),
          ),
        ],
      ),
    );
  }
}

class _RepaymentDialog extends StatefulWidget {
  const _RepaymentDialog({required this.max});

  final int max;

  @override
  State<_RepaymentDialog> createState() => _RepaymentDialogState();
}

class _RepaymentDialogState extends State<_RepaymentDialog> {
  final _amount = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final paise = parsePaise(_amount.text);
    if (paise == null || paise <= 0 || paise > widget.max) {
      setState(() => _error = 'Enter up to ${formatPaise(widget.max)}');
      return;
    }
    Navigator.pop(context, paise);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add repayment'),
        content: TextField(
          controller: _amount,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Amount', prefixText: '₹ ', errorText: _error),
          onSubmitted: (_) => _save(),
        ),
        actions: <Widget>[
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      );
}
