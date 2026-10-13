import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:flutter/material.dart';

class TransactionsPage extends StatelessWidget {
  const TransactionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      // One merged node: the label and the tap action live on the same node (a nested duplicate would break lookups).
      floatingActionButton: MergeSemantics(
        child: Semantics(
          label: 'Add expense',
          child: FloatingActionButton(
            onPressed: () {},
            backgroundColor: AppColors.brand,
            foregroundColor: Colors.white,
            shape: const CircleBorder(),
            child: const Icon(Icons.add_rounded),
          ),
        ),
      ),
      // In bottomNavigationBar (not the body) so the FAB floats ABOVE the nav instead of covering its last item.
      bottomNavigationBar: const BmBottomNav(activeIndex: 2),
      body: Column(
        children: <Widget>[
          const _TransactionsHeader(),
          const _SummaryStrip(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  _DateLabel('Today'),
                  _TransactionListRow(
                    icon: Icons.local_pizza_rounded,
                    color: AppColors.danger,
                    title: 'Pizza Palace',
                    category: 'Dining',
                    time: '7:30 PM',
                    amount: '-Rs 680',
                    meta: 'Receipt',
                  ),
                  _DateLabel('Yesterday'),
                  _TransactionListRow(
                    icon: Icons.shopping_cart_rounded,
                    color: AppColors.success,
                    title: 'Big Basket',
                    category: 'Grocery',
                    time: '2:15 PM',
                    amount: '-Rs 2,340',
                    meta: 'Recurring',
                  ),
                  _TransactionListRow(
                    icon: Icons.lightbulb_rounded,
                    color: Color(0xFF93C5FD),
                    title: 'BESCOM Bill',
                    category: 'Utilities',
                    time: '10:00 AM',
                    amount: '-Rs 1,800',
                  ),
                  _DateLabel('1 May 2026'),
                  _TransactionListRow(
                    icon: Icons.work_rounded,
                    color: AppColors.success,
                    title: 'Salary Credit',
                    category: 'Income',
                    time: '9:00 AM',
                    amount: '+Rs 85,000',
                    positive: true,
                    meta: 'Verified',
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

class _TransactionsHeader extends StatelessWidget {
  const _TransactionsHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 10, 16, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: const <Widget>[
              Expanded(
                  child:
                      Text('Transactions', style: AppTextStyles.sectionTitle)),
              Icon(Icons.download_rounded, color: AppColors.textSecondary),
              SizedBox(width: 14),
              Icon(Icons.search_rounded, color: AppColors.textSecondary),
            ],
          ),
          const SizedBox(height: 12),
          BmCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: const <Widget>[
                Icon(Icons.search_rounded,
                    color: AppColors.textTertiary, size: 18),
                SizedBox(width: 10),
                Text('Search transactions...', style: AppTextStyles.caption),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: const <Widget>[
                BmPill(label: 'All', color: AppColors.brand),
                SizedBox(width: 6),
                BmPill(label: 'Expense', color: AppColors.textSecondary),
                SizedBox(width: 6),
                BmPill(label: 'Income', color: AppColors.success),
                SizedBox(width: 6),
                BmPill(label: 'Dining', color: AppColors.danger),
                SizedBox(width: 6),
                BmPill(label: 'May', color: AppColors.lavender),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: <Widget>[
        _SummaryCell(
            label: 'Total out', value: 'Rs 42,800', color: Color(0xFFFCA5A5)),
        _SummaryCell(
            label: 'Total in', value: 'Rs 85,000', color: Color(0xFF6EE7B7)),
        _SummaryCell(
            label: 'Entries',
            value: '42',
            color: AppColors.textPrimary,
            last: true),
      ],
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
    this.last = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(
            right: last
                ? BorderSide.none
                : const BorderSide(color: AppColors.border),
            bottom: const BorderSide(color: AppColors.border),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: <Widget>[
              Text(label, style: AppTextStyles.caption),
              const SizedBox(height: 2),
              Text(value,
                  style: TextStyle(color: color, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateLabel extends StatelessWidget {
  const _DateLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Text(
        label.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textTertiary,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TransactionListRow extends StatelessWidget {
  const _TransactionListRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.category,
    required this.time,
    required this.amount,
    this.positive = false,
    this.meta,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String category;
  final String time;
  final String amount;
  final bool positive;
  final String? meta;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Icon(icon, color: color, size: 20)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      BmPill(label: category, color: color),
                      const SizedBox(width: 6),
                      Text(time, style: AppTextStyles.caption),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  amount,
                  style: TextStyle(
                    color: positive
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFFCA5A5),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (meta != null) Text(meta!, style: AppTextStyles.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
