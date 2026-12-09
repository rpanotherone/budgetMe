import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/core/widgets/master/master_widgets.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/features/reports/data/reports_repository.dart';

/// Reports: spent, income and what was saved in a month, six months of spending, and where the money went.
class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  /// Months before the current one.
  int _back = 0;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final month = DateTime(now.year, now.month - _back);
    final report = ref.watch(monthReportProvider(month));
    final bm = context.bm;
    return MasterPageShell(
      title: 'Reports',
      subtitle: 'Where your money goes',
      trailing: BmIconAction(
        icon: Icons.download_rounded,
        tooltip: 'Export report',
        onPressed: () => context.push('/export'),
      ),
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              tooltip: 'Previous month',
              icon: const Icon(Icons.chevron_left_rounded),
              onPressed: _back >= 60 ? null : () => setState(() => _back++),
            ),
            Expanded(
              child: Text(DateFormat('MMMM yyyy').format(month),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
            ),
            IconButton(
              tooltip: 'Next month',
              icon: const Icon(Icons.chevron_right_rounded),
              onPressed: _back == 0 ? null : () => setState(() => _back--),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AsyncValueView<MonthReport>(
          value: report,
          onRetry: () => ref.invalidate(monthReportProvider(month)),
          data: (r) => _ReportBody(report: r),
        ),
      ],
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({required this.report});

  final MonthReport report;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    final r = report;
    final monthName = DateFormat('MMMM').format(r.current.month);
    final change = r.changePercent;
    final max = r.months.fold<int>(0, (m, e) => e.spentPaise > m ? e.spentPaise : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(label: 'Spent', value: formatPaise(r.current.spentPaise), color: bm.textPrimary),
            MasterStat(label: 'Income', value: formatPaise(r.current.incomePaise), color: bm.textPrimary),
            MasterStat(
                label: r.savedPaise >= 0 ? 'Saved' : 'Overspent',
                value: formatPaise(r.savedPaise.abs()),
                color: r.savedPaise >= 0 ? bm.successText : bm.dangerText),
          ],
        ),
        const SizedBox(height: 12),
        BmCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Spent, last 6 months',
                  style: TextStyle(color: bm.textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
              if (change != null)
                Text(
                    '${change.abs()}% ${change <= 0 ? 'less' : 'more'} than ${DateFormat('MMMM').format(r.previous.month)}',
                    style: TextStyle(
                        color: change <= 0 ? bm.successText : bm.dangerText,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              const SizedBox(height: 14),
              Semantics(
                label: 'Monthly spend: ${r.months.map((m) => '${m.label} ${formatPaise(m.spentPaise)}').join(', ')}',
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
                                    heightFactor: max == 0 ? 0 : r.months[i].spentPaise / max,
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
                                Text(r.months[i].label, style: TextStyle(color: bm.textSecondary, fontSize: 11)),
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
        ),
        MasterSectionLabel('Where it went in $monthName'),
        if (r.categories.isEmpty)
          BmCard(child: Text('Nothing was spent in $monthName.', style: TextStyle(color: bm.textSecondary)))
        else
          BmCard(
            child: Column(
              children: <Widget>[
                for (final c in r.categories)
                  MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(c.name,
                                style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w700)),
                          ),
                          Text('${(c.paise * 100 / r.current.spentPaise).round()}%',
                              style: TextStyle(color: bm.textSecondary, fontSize: 12)),
                          const SizedBox(width: 12),
                          Text(formatPaise(c.paise),
                              style: TextStyle(color: bm.textPrimary, fontWeight: FontWeight.w800)),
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
