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
      title: 'Owe ₹2,22,500',
      subtitle: 'Net position',
      trailing: BmIconAction(
        icon: Icons.add_rounded,
        tooltip: 'Add loan',
        onPressed: comingSoon(context, 'Add loan'),
      ),
      children: <Widget>[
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

class _LoanList extends StatelessWidget {
  const _LoanList();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: <Widget>[
          MasterIconRow(
            comingSoon: 'Loan details',
            icon: Icons.account_balance_rounded,
            color: context.bm.danger,
            title: 'HDFC Home Loan',
            subtitle: '8.5% | 180 EMIs left',
            trailing: _AmountTrail(
                value: '₹42L', meta: '₹22,500/mo', color: context.bm.danger),
          ),
          MasterIconRow(
            comingSoon: 'Loan details',
            icon: Icons.person_rounded,
            color: context.bm.amber,
            title: 'Ramesh friend',
            subtitle: '0% | Due 30 Jun',
            trailing: _AmountTrail(
                value: '₹25,000', meta: 'Due soon', color: context.bm.amber),
          ),
          MasterIconRow(
            comingSoon: 'Loan details',
            icon: Icons.credit_card_rounded,
            color: context.bm.danger,
            title: 'SBI Credit Card',
            subtitle: '36% | Revolving',
            trailing: _AmountTrail(
                value: '₹12,500', meta: 'Overdue', color: context.bm.danger),
            last: true,
          ),
        ],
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
