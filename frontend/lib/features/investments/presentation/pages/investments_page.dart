import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/investments/data/investments_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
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

/// Allocation bars derived from the same holdings as the portfolio card (cleanup: consistent numbers).
class _AllocationBars extends ConsumerWidget {
  const _AllocationBars();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(portfolioProvider).valueOrNull;
    if (p == null || p.holdings.isEmpty) return const SizedBox.shrink();
    final total = p.currentValue;
    final max = p.holdings.fold<double>(0, (m, h) => h.value > m ? h.value : m);
    return Semantics(
      label: 'Allocation: ${p.holdings.map((h) => '${h.name} ${(h.value / total * 100).round()} percent').join(', ')}',
      excludeSemantics: true,
      child: BmCard(
        child: SizedBox(
          // R3-3: room for the two text lines grows with the text scale.
          height: 90 + MediaQuery.textScalerOf(context).scale(1) * 44,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (final h in p.holdings)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: <Widget>[
                      Text('${(h.value / total * 100).round()}%',
                          style: TextStyle(
                              color: context.bm.textSecondary, fontSize: 11)),
                      const SizedBox(height: 4),
                      Container(
                        height: 82 * h.value / max,
                        width: 28,
                        decoration: BoxDecoration(
                          color: context.bm.tone(h.tone),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(h.name.split(' ').first,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.bm.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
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

/// Overall return, from the same portfolio (cleanup: replaces the hard-coded XIRR / Nifty numbers).
class _XirrCard extends ConsumerWidget {
  const _XirrCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(portfolioProvider).valueOrNull;
    if (p == null) return const SizedBox.shrink();
    final up = p.gain >= 0;
    return BmCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Overall return', style: context.bmText.caption),
                Text(
                  _pct(p.gainPercent),
                  style: TextStyle(
                    color: up ? context.bm.successText : context.bm.dangerText,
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
              Text('Invested', style: context.bmText.caption),
              Text(
                formatInr(p.invested),
                style: TextStyle(
                  color: context.bm.textPrimary,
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
