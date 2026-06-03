import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';

class LoansPage extends StatelessWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Owe Rs 2,22,500',
      subtitle: 'Net position',
      trailing: const Icon(Icons.add_rounded, color: AppColors.textSecondary),
      children: const <Widget>[
        MasterToggle(items: <String>['Borrowed', 'Lent', 'EMI']),
        SizedBox(height: 12),
        MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(
                label: 'I owe', value: 'Rs 2,22,500', color: AppColors.danger),
            MasterStat(
                label: 'Owed to me',
                value: 'Rs 18,000',
                color: AppColors.success),
          ],
        ),
        MasterSectionLabel('Active loans'),
        _LoanList(),
        MasterSectionLabel('Next EMIs'),
        _EmiCard(),
        SizedBox(height: 12),
        _RepaymentCard(),
        SizedBox(height: 14),
        BmButton(label: 'Record Repayment'),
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
        children: const <Widget>[
          MasterIconRow(
            icon: Icons.account_balance_rounded,
            color: AppColors.danger,
            title: 'HDFC Home Loan',
            subtitle: '8.5% | 180 EMIs left',
            trailing: _AmountTrail(
                value: 'Rs 42L', meta: 'Rs 22,500/mo', color: AppColors.danger),
          ),
          MasterIconRow(
            icon: Icons.person_rounded,
            color: AppColors.amber,
            title: 'Ramesh friend',
            subtitle: '0% | Due 30 Jun',
            trailing: _AmountTrail(
                value: 'Rs 25,000', meta: 'Due soon', color: AppColors.amber),
          ),
          MasterIconRow(
            icon: Icons.credit_card_rounded,
            color: AppColors.danger,
            title: 'SBI Credit Card',
            subtitle: '36% | Revolving',
            trailing: _AmountTrail(
                value: 'Rs 12,500', meta: 'Overdue', color: AppColors.danger),
            last: true,
          ),
        ],
      ),
    );
  }
}

class _EmiCard extends StatelessWidget {
  const _EmiCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: const <Widget>[
          _EmiRow(
              title: 'HDFC Home Loan',
              date: '1 Jun 2026',
              amount: 'Rs 22,500',
              status: '3 days',
              color: AppColors.amber),
          Divider(color: AppColors.border),
          _EmiRow(
              title: 'SBI Credit Card',
              date: '28 May 2026',
              amount: 'Rs 12,500',
              status: 'Overdue',
              color: AppColors.danger),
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
              Text(title, style: const TextStyle(color: Colors.white)),
              Text(date, style: AppTextStyles.caption),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(amount,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w900)),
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
          const Text('HDFC Home Loan repayment',
              style: AppTextStyles.sectionTitle),
          const SizedBox(height: 8),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Paid Rs 18L', style: AppTextStyles.caption),
              Text('Remaining Rs 42L', style: AppTextStyles.caption),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(
              value: 0.30,
              minHeight: 7,
              color: AppColors.success,
              backgroundColor: AppColors.field,
            ),
          ),
          const SizedBox(height: 5),
          const Text('30% complete | 15 years left',
              style: AppTextStyles.caption),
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
            style: TextStyle(color: color, fontWeight: FontWeight.w900)),
        Text(meta, style: AppTextStyles.caption),
      ],
    );
  }
}
