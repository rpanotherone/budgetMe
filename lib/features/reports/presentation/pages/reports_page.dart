import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Budget vs Actual',
      trailing:
          const Icon(Icons.download_rounded, color: AppColors.textSecondary),
      children: const <Widget>[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            BmPill(label: 'May 2026', color: AppColors.brand),
            BmPill(label: 'Apr 2026', color: AppColors.textSecondary),
            BmPill(label: 'Q1 2026', color: AppColors.textSecondary),
            BmPill(label: 'Custom', color: AppColors.textSecondary),
          ],
        ),
        SizedBox(height: 12),
        MasterStatGrid(
          stats: <MasterStat>[
            MasterStat(
                label: 'Budget', value: 'Rs 60k', color: AppColors.textPrimary),
            MasterStat(
                label: 'Actual', value: 'Rs 42.8k', color: AppColors.danger),
            MasterStat(
                label: 'Variance',
                value: '+Rs 17.2k',
                color: AppColors.success),
          ],
        ),
        MasterSectionLabel('Category breakdown'),
        _ReportBars(),
        MasterSectionLabel('Monthly trend'),
        _TrendCard(),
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
              amount: 'Rs 9,200 / Rs 10,000',
              status: '92% - Warning',
              value: 0.92,
              color: AppColors.danger),
          _ReportBar(
              name: 'Groceries',
              amount: 'Rs 6,500 / Rs 10,000',
              status: '65% - On track',
              value: 0.65,
              color: AppColors.success),
          _ReportBar(
              name: 'Transport',
              amount: 'Rs 4,800 / Rs 8,500',
              status: '56% - On track',
              value: 0.56,
              color: AppColors.lavender),
          _ReportBar(
              name: 'Utilities',
              amount: 'Rs 1,800 / Rs 10,000',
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
