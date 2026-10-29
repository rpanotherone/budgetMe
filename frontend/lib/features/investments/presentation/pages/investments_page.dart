import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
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
          BmPill(label: '+12.4%', color: context.bm.success),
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
      (label: 'Stocks', height: 82, color: context.bm.brand),
      (label: 'MF', height: 58, color: context.bm.success),
      (label: 'Gold', height: 36, color: context.bm.amber),
      (label: 'FD', height: 26, color: context.bm.chartPalette[4]),
      (label: 'RE', height: 18, color: context.bm.chartPalette[5]),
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              Text('48%', style: context.bmText.caption),
              Text('28%', style: context.bmText.caption),
              Text('13%', style: context.bmText.caption),
              Text('7%', style: context.bmText.caption),
              Text('4%', style: context.bmText.caption),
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
        children: <Widget>[
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.trending_up_rounded,
            color: context.bm.accent,
            title: 'Reliance Ind.',
            subtitle: 'NSE | 12 shares',
            trailing:
                _MoneyTrail(value: '₹36,240', meta: '+18.2%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.account_balance_rounded,
            color: context.bm.success,
            title: 'Mirae Asset MF',
            subtitle: 'SIP | ₹5,000/mo',
            trailing:
                _MoneyTrail(value: '₹1,34,200', meta: '+9.4%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.paid_rounded,
            color: context.bm.amber,
            title: 'SGB Gold 2022',
            subtitle: '4g | Sovereign',
            trailing:
                _MoneyTrail(value: '₹62,800', meta: '+6.1%', good: true),
          ),
          MasterIconRow(
            comingSoon: 'Holding details',
            icon: Icons.trending_down_rounded,
            color: context.bm.danger,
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
          style: TextStyle(
            color: context.bm.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
        Text(
          meta,
          style: TextStyle(
            color: context.bm.legible(good ? context.bm.success : context.bm.danger),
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
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('XIRR overall', style: context.bmText.caption),
                Text(
                  '14.7%',
                  style: TextStyle(
                    color: context.bm.success,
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
              Text('vs Nifty 50', style: context.bmText.caption),
              Text(
                '+2.3%',
                style: TextStyle(
                  color: context.bm.amber,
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
