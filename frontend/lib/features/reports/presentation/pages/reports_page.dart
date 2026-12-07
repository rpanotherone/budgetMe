import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/bm_text_styles.dart';
import 'package:spenticals/features/reports/data/reports_repository.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final thisMonth = DateFormat('MMM yyyy').format(now);
    final lastMonth =
        DateFormat('MMM yyyy').format(DateTime(now.year, now.month - 1));
    final quarter = 'Q${(now.month - 1) ~/ 3 + 1} ${now.year}';
    return MasterPageShell(
      title: 'Reports',
      subtitle: 'Budget vs actual',
      trailing: BmIconAction(
        icon: Icons.download_rounded,
        tooltip: 'Export report',
        onPressed: () => context.push('/export'),
      ),
      children: <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            BmPill(label: thisMonth, color: context.bm.brand),
            ComingSoonTap(
              label: '$lastMonth report',
              borderRadius: BorderRadius.circular(999),
              child: BmPill(label: lastMonth, color: context.bm.textSecondary),
            ),
            ComingSoonTap(
              label: '$quarter report',
              borderRadius: BorderRadius.circular(999),
              child: BmPill(label: quarter, color: context.bm.textSecondary),
            ),
            ComingSoonTap(
              label: 'Custom range report',
              borderRadius: BorderRadius.all(Radius.circular(999)),
              child: BmPill(label: 'Custom', color: context.bm.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(
                label: 'Budget', value: '₹60k', color: context.bm.textPrimary),
            MasterStat(
                label: 'Actual', value: '₹42.8k', color: context.bm.danger),
            MasterStat(
                label: 'Variance', value: '+₹17.2k', color: context.bm.success),
          ],
        ),
        const SizedBox(height: 12),
        const _SixMonthCard(),
        const _WhereItWent(),
        const MasterSectionLabel('Category breakdown'),
        const _ReportBars(),
        const MasterSectionLabel('Monthly trend'),
        const _TrendCard(),
        const _ReportTip(),
      ],
    );
  }
}

class _ReportBars extends StatelessWidget {
  const _ReportBars();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: <Widget>[
          _ReportBar(
              name: 'Dining',
              amount: '₹9,200 / ₹10,000',
              status: '92% - Warning',
              value: 0.92,
              color: context.bm.danger),
          _ReportBar(
              name: 'Groceries',
              amount: '₹6,500 / ₹10,000',
              status: '65% - On track',
              value: 0.65,
              color: context.bm.success),
          _ReportBar(
              name: 'Transport',
              amount: '₹4,800 / ₹8,500',
              status: '56% - On track',
              value: 0.56,
              color: context.bm.accent),
          _ReportBar(
              name: 'Utilities',
              amount: '₹1,800 / ₹10,000',
              status: '18% - Under',
              value: 0.18,
              color: context.bm.chartBlue),
        ],
      ),
    );
  }
}

class _ReportBar extends StatelessWidget {
  const _ReportBar({
    required this.name,
    required this.amount,
    required this.status,
    required this.value,
    required this.color,
  });

  final String name;
  final String amount;
  final String status;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                  child: Text(name,
                      style: TextStyle(
                          color: context.bm.textPrimary,
                          fontWeight: FontWeight.w800))),
              Text(amount,
                  // R3-4: text uses the legible variant of the bar colour.
                  style: TextStyle(
                      color: context.bm.legible(color),
                      fontSize: 12,
                      fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 7,
              color: color,
              backgroundColor: context.bm.field,
            ),
          ),
          const SizedBox(height: 3),
          Align(
              alignment: Alignment.centerLeft,
              child:
                  Text(status,
                      style: TextStyle(
                          color: context.bm.legible(color),
                          fontSize: 11,
                          fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: SizedBox(
        height: 100,
        width: double.infinity,
        child: CustomPaint(
          painter: _TrendPainter(
            budgetLine: context.bm.textPrimary.withValues(alpha: 0.2),
            actualLine: context.bm.brand,
          ),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.budgetLine, required this.actualLine});

  final Color budgetLine;
  final Color actualLine;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint budget = Paint()
      ..color = budgetLine
      ..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.52),
        Offset(size.width, size.height * 0.52), budget);

    final Paint actual = Paint()
      ..color = actualLine
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final Path path = Path()
      ..moveTo(0, size.height * 0.78)
      ..lineTo(size.width * 0.18, size.height * 0.65)
      ..lineTo(size.width * 0.36, size.height * 0.48)
      ..lineTo(size.width * 0.55, size.height * 0.58)
      ..lineTo(size.width * 0.74, size.height * 0.34)
      ..lineTo(size.width, size.height * 0.52);
    canvas.drawPath(path, actual);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) =>
      old.budgetLine != budgetLine || old.actualLine != actualLine;
}

/// v2 (design/v2/Reports): "Spent, last 6 months" total, change, and six bars with the current month highlighted.
class _SixMonthCard extends ConsumerWidget {
  const _SixMonthCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(reportsSummaryProvider).valueOrNull;
    if (r == null) return const SizedBox.shrink();
    final bm = context.bm;
    final max = r.months.fold<double>(0, (m, e) => e.amount > m ? e.amount : m);
    final less = r.changePercent < 0;
    return BmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Spent, last 6 months',
              style: TextStyle(
                  color: bm.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(formatInr(r.sixMonthTotal),
              style: TextStyle(
                  color: bm.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w900)),
          Text(
              '${r.changePercent.abs()}% ${less ? 'less' : 'more'} than before',
              style: TextStyle(
                  color: less ? bm.successText : bm.dangerText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          Semantics(
            label: 'Monthly spend: ${r.months.map((m) => '${m.month} ${formatInr(m.amount)}').join(', ')}',
            excludeSemantics: true,
            child: SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  for (var i = 0; i < r.months.length; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            Flexible(
                              child: FractionallySizedBox(
                                heightFactor:
                                    max == 0 ? 0 : r.months[i].amount / max,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: i == r.months.length - 1
                                        ? bm.accent
                                        : bm.accent.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(r.months[i].month,
                                style: TextStyle(
                                    color: bm.textSecondary, fontSize: 11)),
                          ],
                        ),
                      ),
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

/// v2 "Where it went in (month)": category, share of the month and amount.
class _WhereItWent extends ConsumerWidget {
  const _WhereItWent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(reportsSummaryProvider).valueOrNull;
    if (r == null) return const SizedBox.shrink();
    final bm = context.bm;
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        MasterSectionLabel('Where it went in ${DateFormat('MMMM').format(now)}'),
        BmCard(
          child: Column(
            children: <Widget>[
              for (final c in r.categories)
                MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: bm.tone(c.tone), shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(c.name,
                              style: TextStyle(
                                  color: bm.textPrimary,
                                  fontWeight: FontWeight.w700)),
                        ),
                        Text(
                            '${r.monthSpent == 0 ? 0 : (c.amount / r.monthSpent * 100).round()}%',
                            style: TextStyle(
                                color: bm.textSecondary, fontSize: 12)),
                        const SizedBox(width: 12),
                        Text(formatInr(c.amount),
                            style: TextStyle(
                                color: bm.textPrimary,
                                fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportTip extends ConsumerWidget {
  const _ReportTip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(reportsSummaryProvider).valueOrNull;
    if (r == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.bm.brandContainer,
          border: Border.all(color: context.bm.brandContainerBorder),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(r.tip, style: context.bmText.body),
      ),
    );
  }
}
