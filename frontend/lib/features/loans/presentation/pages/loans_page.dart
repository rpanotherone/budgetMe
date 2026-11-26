import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:budgetme/features/loans/data/loans_repository.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoansPage extends StatelessWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Loans & EMIs',
      subtitle: 'You owe ₹2,22,500',
      trailing: BmIconAction(
        icon: Icons.add_rounded,
        tooltip: 'Add loan',
        onPressed: comingSoon(context, 'Add loan'),
      ),
      children: <Widget>[
        const _OutstandingCard(),
        SizedBox(height: 12),
        MasterToggle(items: <String>['Borrowed', 'Lent', 'EMI']),
        SizedBox(height: 12),
        MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(
                label: 'I owe', value: '₹2,22,500', color: context.bm.danger),
            MasterStat(
                label: 'Owed to me',
                value: '₹18,000',
                color: context.bm.success),
          ],
        ),
        MasterSectionLabel('Active loans'),
        _LoanList(),
        const _LoanProgressList(),
        MasterSectionLabel('Next EMIs'),
        _EmiCard(),
        SizedBox(height: 12),
        _RepaymentCard(),
        SizedBox(height: 14),
        BmComingSoonButton(label: 'Record Repayment'),
      ],
    );
  }
}

class _LoanList extends ConsumerWidget {
  const _LoanList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(activeLoansProvider);
    return AsyncValueView<List<Loan>>(
      value: loans,
      onRetry: () => ref.invalidate(activeLoansProvider),
      data: (list) => BmCard(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: <Widget>[
            for (var i = 0; i < list.length; i++)
              MasterIconRow(
                comingSoon: 'Loan details',
                icon: list[i].icon,
                color: context.bm.tone(list[i].tone),
                title: list[i].name,
                subtitle: list[i].detail,
                trailing: _AmountTrail(
                    value: list[i].amount,
                    meta: list[i].meta,
                    color: context.bm.tone(list[i].tone)),
                last: i == list.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _EmiCard extends ConsumerWidget {
  const _EmiCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    return BmCard(
      child: Column(
        children: <Widget>[
          _EmiRow(
              title: 'HDFC Home Loan',
              date: dayMonthYear(now.add(const Duration(days: 3))),
              amount: '₹22,500',
              status: '3 days',
              color: context.bm.amber),
          Divider(color: context.bm.border),
          _EmiRow(
              title: 'SBI Credit Card',
              date: dayMonthYear(now.subtract(const Duration(days: 3))),
              amount: '₹12,500',
              status: 'Overdue',
              color: context.bm.danger),
        ],
      ),
    );
  }
}

class _EmiRow extends StatelessWidget {
  const _EmiRow({
    required this.title,
    required this.date,
    required this.amount,
    required this.status,
    required this.color,
  });

  final String title;
  final String date;
  final String amount;
  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: TextStyle(color: context.bm.textPrimary)),
              Text(date, style: context.bmText.caption),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(amount,
                style: TextStyle(
                    color: context.bm.textPrimary,
                    fontWeight: FontWeight.w900)),
            BmPill(label: status, color: color),
          ],
        ),
      ],
    );
  }
}

class _RepaymentCard extends StatelessWidget {
  const _RepaymentCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('HDFC Home Loan repayment', style: context.bmText.sectionTitle),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Paid ₹18L', style: context.bmText.caption),
              Text('Remaining ₹42L', style: context.bmText.caption),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: 0.30,
              minHeight: 7,
              color: context.bm.success,
              backgroundColor: context.bm.field,
            ),
          ),
          const SizedBox(height: 5),
          Text('30% complete | 15 years left', style: context.bmText.caption),
        ],
      ),
    );
  }
}

class _AmountTrail extends StatelessWidget {
  const _AmountTrail({
    required this.value,
    required this.meta,
    required this.color,
  });

  final String value;
  final String meta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Text(value,
            style: TextStyle(
                color: context.bm.legible(color), fontWeight: FontWeight.w900)),
        Text(meta, style: context.bmText.caption),
      ],
    );
  }
}

/// v2 total-outstanding card (design/v2/Loans).
class _OutstandingCard extends ConsumerWidget {
  const _OutstandingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref.watch(loansOutstandingProvider).valueOrNull;
    if (o == null) return const SizedBox.shrink();
    final bm = context.bm;
    return MergeSemantics(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bm.brandContainer,
          border: Border.all(color: bm.brandContainerBorder),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Total outstanding',
                style: TextStyle(color: bm.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            Text(formatInr(o.total),
                style: TextStyle(
                    color: bm.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
                'EMIs this month ${formatInr(o.emisThisMonth)} · ${o.incomeSharePercent}% of income',
                style: TextStyle(color: bm.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// v2 per-loan repayment progress for loans that carry one.
class _LoanProgressList extends ConsumerWidget {
  const _LoanProgressList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = (ref.watch(activeLoansProvider).valueOrNull ?? const <Loan>[])
        .where((l) => l.progress != null)
        .toList();
    if (loans.isEmpty) return const SizedBox.shrink();
    final bm = context.bm;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: BmCard(
        child: Column(
          children: <Widget>[
            for (final l in loans)
              Semantics(
                label:
                    '${l.name} repayment, ${(l.progress! * 100).round()} percent',
                excludeSemantics: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(l.name,
                                style: TextStyle(
                                    color: bm.textPrimary,
                                    fontWeight: FontWeight.w700)),
                          ),
                          Text('${(l.progress! * 100).round()}%',
                              style: TextStyle(
                                  color: bm.successText,
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: l.progress,
                          minHeight: 7,
                          color: bm.success,
                          backgroundColor: bm.field,
                        ),
                      ),
                      if (l.progressLabel != null) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(l.progressLabel!,
                            style: TextStyle(
                                color: bm.textSecondary, fontSize: 12)),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
