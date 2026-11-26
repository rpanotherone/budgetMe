import 'package:budgetme/core/formatting/money.dart';
import 'package:budgetme/core/widgets/states/bm_states.dart';
import 'package:budgetme/features/investments/data/investments_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';

class InvestmentsPage extends StatelessWidget {
  const InvestmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Investments',
      trailing: Row(
        children: <Widget>[
          BmIconAction(
            icon: Icons.add_rounded,
            tooltip: 'Add investment',
            onPressed: comingSoon(context, 'Add investment'),
          ),
        ],
      ),
      children: const <Widget>[
        _PortfolioCard(),
        SizedBox(height: 12),
        MasterToggle(items: <String>['Portfolio', 'Add new', 'P&L']),
        MasterSectionLabel('Allocation'),
        _AllocationBars(),
        MasterSectionLabel('Holdings'),
        _HoldingsList(),
        SizedBox(height: 12),
        _SipCard(),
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
      (label: 'FD', height: 26, color: context.bm.chartPalette[5]),
      (label: 'RE', height: 18, color: context.bm.chartPalette[6]),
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

/// Holdings rows from [portfolioProvider] (design/v2/Investments).
class _HoldingsList extends ConsumerWidget {
  const _HoldingsList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncValueView<Portfolio>(
      value: ref.watch(portfolioProvider),
      onRetry: () => ref.invalidate(portfolioProvider),
      data: (p) => BmCard(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: <Widget>[
            for (var i = 0; i < p.holdings.length; i++)
              MasterIconRow(
                comingSoon: 'Holding details',
                icon: p.holdings[i].icon,
                color: context.bm.tone(p.holdings[i].tone),
                title: p.holdings[i].name,
                subtitle: p.holdings[i].meta,
                trailing: _MoneyTrail(
                  value: formatInr(p.holdings[i].value),
                  meta: _pct(p.holdings[i].gainPercent),
                  good: p.holdings[i].gainPercent >= 0,
                ),
                last: i == p.holdings.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

String _pct(double v) =>
    '${v >= 0 ? '+' : minusSign}${v.abs().toStringAsFixed(1)}%';

/// v2 portfolio card: current value and overall gain.
class _PortfolioCard extends ConsumerWidget {
  const _PortfolioCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(portfolioProvider).valueOrNull;
    if (p == null) return const SizedBox.shrink();
    final bm = context.bm;
    final up = p.gain >= 0;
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
            Text('Current value',
                style: TextStyle(color: bm.textSecondary, fontSize: 12)),
            const SizedBox(height: 4),
            Text(formatInr(p.currentValue),
                style: TextStyle(
                    color: bm.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(
                '${formatInr(p.gain, showPlus: true)} (${_pct(p.gainPercent).replaceFirst('+', '')}) overall',
                style: TextStyle(
                    color: up ? bm.successText : bm.dangerText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

/// v2 "SIPs this month" line.
class _SipCard extends ConsumerWidget {
  const _SipCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(portfolioProvider).valueOrNull;
    if (p == null) return const SizedBox.shrink();
    final bm = context.bm;
    return BmCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('SIPs this month',
                    style: TextStyle(
                        color: bm.textPrimary, fontWeight: FontWeight.w800)),
                Text('Counted in your Savings envelope',
                    style: TextStyle(color: bm.textSecondary, fontSize: 12)),
              ],
            ),
          ),
          Text(formatInr(p.sipsThisMonth),
              style: TextStyle(
                  color: bm.textPrimary, fontWeight: FontWeight.w900)),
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
            color: context.bm
                .legible(good ? context.bm.success : context.bm.danger),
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
