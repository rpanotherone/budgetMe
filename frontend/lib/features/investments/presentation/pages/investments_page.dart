import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';

class InvestmentsPage extends StatelessWidget {
  const InvestmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: '₹4,82,300',
      subtitle: 'Portfolio value',
      trailing: Row(
        children: <Widget>[
          const BmPill(label: '+12.4%', color: AppColors.success),
          const SizedBox(width: 8),
          BmIconAction(
            icon: Icons.add_rounded,
            tooltip: 'Add investment',
            onPressed: comingSoon(context, 'Add investment'),
          ),
        ],
      ),
      children: const <Widget>[
        MasterToggle(items: <String>['Portfolio', 'Add new', 'P&L']),
        MasterSectionLabel('Allocation'),
        _AllocationBars(),
        MasterSectionLabel('Holdings'),
        _HoldingsList(),
        SizedBox(height: 12),
        _XirrCard(),
      ],
    );
  }
}

class _AllocationBars extends StatelessWidget {
  const _AllocationBars();

  @override
  Widget build(BuildContext context) {
    final bars = <({String label, double height, Color color})>[
      (label: 'Stocks', height: 82, color: AppColors.brand),
      (label: 'MF', height: 58, color: AppColors.success),
      (label: 'Gold', height: 36, color: AppColors.amber),
      (label: 'FD', height: 26, color: Color(0xFF3B82F6)),
      (label: 'RE', height: 18, color: Color(0xFFEC4899)),
    ];

    return BmCard(
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 116,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: bars
                  .map(
                    (bar) => Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          Container(
                            height: bar.height,
                            width: 28,
                            decoration: BoxDecoration(
                              color: bar.color,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            bar.label,
                            style: TextStyle(
                              color: bar.color,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              Text('48%', style: AppTextStyles.caption),
              Text('28%', style: AppTextStyles.caption),
              Text('13%', style: AppTextStyles.caption),
              Text('7%', style: AppTextStyles.caption),
              Text('4%', style: AppTextStyles.caption),
            ],
          ),
        ],
      ),
    );
  }
}

class _HoldingsList extends StatelessWidget {
  const _HoldingsList();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: const <Widget>[
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.trending_up_rounded,
            color: AppColors.lavender,
            title: 'Reliance Ind.',
            subtitle: 'NSE | 12 shares',
            trailing:
                _MoneyTrail(value: '₹36,240', meta: '+18.2%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.account_balance_rounded,
            color: AppColors.success,
            title: 'Mirae Asset MF',
            subtitle: 'SIP | ₹5,000/mo',
            trailing:
                _MoneyTrail(value: '₹1,34,200', meta: '+9.4%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.paid_rounded,
            color: AppColors.amber,
            title: 'SGB Gold 2022',
            subtitle: '4g | Sovereign',
            trailing:
                _MoneyTrail(value: '₹62,800', meta: '+6.1%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.trending_down_rounded,
            color: AppColors.danger,
            title: 'Zomato Ltd.',
            subtitle: 'NSE | 200 shares',
            trailing:
                _MoneyTrail(value: '₹24,600', meta: '-3.8%', good: false),
            last: true,
          ),
        ],
      ),
    );
  }
}

class _MoneyTrail extends StatelessWidget {
  const _MoneyTrail({
    required this.value,
    required this.meta,
    required this.good,
  });

  final String value;
  final String meta;
  final bool good;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
        Text(
          meta,
          style: TextStyle(
            color: AppColors.legible(good ? AppColors.success : AppColors.danger),
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

class _XirrCard extends StatelessWidget {
  const _XirrCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        children: const <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('XIRR overall', style: AppTextStyles.caption),
                Text(
                  '14.7%',
                  style: TextStyle(
                    color: AppColors.success,
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text('vs Nifty 50', style: AppTextStyles.caption),
              Text(
                '+2.3%',
                style: TextStyle(
                  color: AppColors.amber,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
