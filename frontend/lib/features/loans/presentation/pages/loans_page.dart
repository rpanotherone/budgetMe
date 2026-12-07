import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/loans/data/loans_repository.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoansPage extends ConsumerWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // R3-1: every total is computed from the loans.
    final o = ref.watch(loansOutstandingProvider).valueOrNull;
    return MasterPageShell(
      title: 'Loans & EMIs',
      subtitle: o == null ? null : 'You owe ${formatInr(o.total)}',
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
                label: 'I owe',
                value: o == null ? '—' : formatInr(o.total),
                color: context.bm.danger),
            MasterStat(
                label: 'Owed to me',
                value: o == null ? '—' : formatInr(o.owedToMe),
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
      data: (all) => _rows(context, all.where((l) => !l.lent).toList()),
    );
  }

  Widget _rows(BuildContext context, List<Loan> list) {
    return BmCard(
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
      );
  }
}

/// Next EMIs from the loans (R3-2: same figures as Recurring).
class _EmiCard extends ConsumerWidget {
  const _EmiCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final loans = (ref.watch(activeLoansProvider).valueOrNull ?? const <Loan>[])
        .where((l) => !l.lent && l.emi > 0 && l.dueInDays != null)
        .toList()
      ..sort((a, b) => a.dueInDays!.compareTo(b.dueInDays!));
    if (loans.isEmpty) return const SizedBox.shrink();
    return BmCard(
      child: Column(
        children: <Widget>[
          for (var i = 0; i < loans.length; i++) ...<Widget>[
            if (i > 0) Divider(color: context.bm.border),
            _EmiRow(
                title: loans[i].name,
                date: dayMonthYear(now.add(Duration(days: loans[i].dueInDays!))),
                amount: formatInr(loans[i].emi),
                status: loans[i].dueInDays == 1
                    ? 'Tomorrow'
                    : '${loans[i].dueInDays} days',
                color: loans[i].dueInDays! <= 3
                    ? context.bm.amber
                    : context.bm.accent),
          ],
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

/// Repayment of the largest loan with a schedule, from the same data.
class _RepaymentCard extends ConsumerWidget {
  const _RepaymentCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = (ref.watch(activeLoansProvider).valueOrNull ?? const <Loan>[])
        .where((l) => l.progress != null)
        .toList();
    if (loans.isEmpty) return const SizedBox.shrink();
    final l = loans.first;
    final pct = (l.progress! * 100).round();
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('${l.name} repayment', style: context.bmText.sectionTitle),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: <Widget>[
              Text(l.progressLabel ?? '', style: context.bmText.caption),
              Text('Remaining ${formatInr(l.outstanding)}',
                  style: context.bmText.caption),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: l.progress,
              minHeight: 7,
              color: context.bm.success,
              backgroundColor: context.bm.field,
            ),
          ),
          const SizedBox(height: 5),
          Text('$pct% complete', style: context.bmText.caption),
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
        .where((l) => l.progress != null && !l.lent)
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
