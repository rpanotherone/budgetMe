import 'package:spenticals/core/formatting/money.dart';
import 'package:spenticals/core/mock/v2_mock_repositories.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/time/clock.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/widgets/buttons/bm_button.dart';
import 'package:spenticals/core/widgets/display/bm_card.dart';
import 'package:spenticals/core/widgets/display/bm_pill.dart';
import 'package:spenticals/core/widgets/layout/bm_page.dart';
import 'package:spenticals/core/widgets/states/bm_states.dart';
import 'package:spenticals/core/widgets/v2/bm_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const List<String> _weekday = <String>[
  'Mo',
  'Tu',
  'We',
  'Th',
  'Fr',
  'Sa',
  'Su'
];
const List<String> _month = <String>[
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', //
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
];

/// Recurring & bills (design/v2/Recurring): a 7-day strip, the next 14 days of bills, add button.
class RecurringPage extends ConsumerWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(recurringBillsProvider);
    final now = ref.watch(clockProvider)();
    return BmPage(
      body: Column(
        children: <Widget>[
          const BmPageHeader(title: 'Recurring & bills', showBack: true),
          Expanded(
            child: AsyncValueView<List<RecurringBill>>(
              value: bills,
              onRetry: () => ref.invalidate(recurringBillsProvider),
              data: (list) {
                final total = list
                    .where((b) => b.dueInDays <= 14)
                    .fold<double>(0, (s, b) => s + b.amount);
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    _WeekStrip(now: now, bills: list),
                    BmSectionLabel(
                        'Upcoming · ${formatInr(total)} in the next 14 days'),
                    BmCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        children: <Widget>[
                          for (var i = 0; i < list.length; i++)
                            _BillRow(
                              bill: list[i],
                              date: now.add(Duration(days: list[i].dueInDays)),
                              last: i == list.length - 1,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    BmButton(
                      label: 'Add recurring payment',
                      icon: Icons.add_rounded,
                      variant: BmButtonVariant.secondary,
                      onPressed: comingSoon(context, 'Add recurring payment'),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.now, required this.bills});

  final DateTime now;
  final List<RecurringBill> bills;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return Row(
      children: <Widget>[
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(builder: (context) {
              final d = now.add(Duration(days: i));
              final has = bills.any((b) => b.dueInDays == i);
              final today = i == 0;
              return Semantics(
                label:
                    '${_weekday[d.weekday - 1]} ${d.day}${has ? ', bill due' : ''}',
                excludeSemantics: true,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: today ? bm.brand : null,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(_weekday[d.weekday - 1],
                          style: TextStyle(
                              color: today ? bm.onBrand : bm.textTertiary,
                              fontSize: 11)),
                      const SizedBox(height: 2),
                      Text('${d.day}',
                          style: TextStyle(
                              color: today ? bm.onBrand : bm.textPrimary,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: has ? bm.amber : null,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class _BillRow extends StatelessWidget {
  const _BillRow({required this.bill, required this.date, required this.last});

  final RecurringBill bill;
  final DateTime date;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: bm.border)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: bm.field,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: <Widget>[
                  Text(_month[date.month - 1],
                      style: TextStyle(color: bm.textTertiary, fontSize: 10)),
                  Text('${date.day}',
                      style: TextStyle(
                          color: bm.textPrimary, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(bill.name,
                      style: TextStyle(
                          color: bm.textPrimary, fontWeight: FontWeight.w700)),
                  Text(bill.frequency,
                      style: TextStyle(color: bm.textTertiary, fontSize: 12)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text('${bill.estimate ? '~' : ''}${formatInr(bill.amount)}',
                    style: TextStyle(
                        color: bm.textPrimary, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                BmPill(label: bill.status, color: bm.tone(bill.tone)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
