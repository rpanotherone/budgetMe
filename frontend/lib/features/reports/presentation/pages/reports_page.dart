import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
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
      title: 'Budget vs Actual',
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
            BmPill(label: thisMonth, color: AppColors.brand),
            ComingSoonTap(
              label: '$lastMonth report',
              borderRadius: BorderRadius.circular(999),
              child: BmPill(label: lastMonth, color: AppColors.textSecondary),
            ),
            ComingSoonTap(
              label: '$quarter report',
              borderRadius: BorderRadius.circular(999),
              child: BmPill(label: quarter, color: AppColors.textSecondary),
            ),
            const ComingSoonTap(
              label: 'Custom range report',
              borderRadius: BorderRadius.all(Radius.circular(999)),
              child: BmPill(label: 'Custom', color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(
                label: 'Budget', value: '₹60k', color: AppColors.textPrimary),
            MasterStat(
                label: 'Actual', value: '₹42.8k', color: AppColors.danger),
            MasterStat(
                label: 'Variance',
                value: '+₹17.2k',
                color: AppColors.success),
          ],
        ),
        const MasterSectionLabel('Category breakdown'),
        const _ReportBars(),
        const MasterSectionLabel('Monthly trend'),
        const _TrendCard(),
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
        children: const <Widget>[
          _ReportBar(
              name: 'Dining',
              amount: '₹9,200 / ₹10,000',
              status: '92% - Warning',
              value: 0.92,
              color: AppColors.danger),
          _ReportBar(
              name: 'Groceries',
              amount: '₹6,500 / ₹10,000',
              status: '65% - On track',
              value: 0.65,
              color: AppColors.success),
          _ReportBar(
              name: 'Transport',
              amount: '₹4,800 / ₹8,500',
              status: '56% - On track',
              value: 0.56,
              color: AppColors.lavender),
          _ReportBar(
              name: 'Utilities',
              amount: '₹1,800 / ₹10,000',
              status: '18% - Under',
              value: 0.18,
              color: Color(0xFF93C5FD)),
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
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w800))),
              Text(amount,
                  style: TextStyle(
                      color: color, fontSize: 12, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 7,
              color: color,
              backgroundColor: AppColors.field,
            ),
          ),
          const SizedBox(height: 3),
          Align(
              alignment: Alignment.centerLeft,
              child:
                  Text(status, style: TextStyle(color: color, fontSize: 11))),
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
        child: CustomPaint(painter: _TrendPainter()),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint budget = Paint()
      ..color = Colors.white.withValues(alpha: 0.2)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(0, size.height * 0.52),
        Offset(size.width, size.height * 0.52), budget);

    final Paint actual = Paint()
      ..color = AppColors.brand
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
