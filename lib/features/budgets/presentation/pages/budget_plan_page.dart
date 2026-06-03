import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/progress/bm_step_indicator.dart';
import 'package:flutter/material.dart';

class BudgetPlanPage extends StatelessWidget {
  const BudgetPlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        children: <Widget>[
          Expanded(
            child: BmScreen(
              padding: EdgeInsets.zero,
              child: Column(
                children: <Widget>[
                  const _BudgetHeader(),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const <Widget>[
                          BmStepIndicator(
                            currentStep: 1,
                            labels: <String>['Details', 'Allocate', 'Review'],
                          ),
                          SizedBox(height: 18),
                          _PlanSummaryCard(),
                          SizedBox(height: 12),
                          _UnallocatedCard(),
                          SizedBox(height: 18),
                          Text(
                            'Category allocations',
                            style: AppTextStyles.sectionTitle,
                          ),
                          SizedBox(height: 10),
                          _AllocationList(),
                          SizedBox(height: 12),
                          _AddCategoryButton(),
                          SizedBox(height: 12),
                          _ThresholdNote(),
                          SizedBox(height: 20),
                          BmButton(label: 'Continue to Review'),
                          SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const BmBottomNav(activeIndex: 1),
        ],
      ),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  const _BudgetHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.paddingOf(context).top + 10,
        16,
        12,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: <Widget>[
          IconButton.filledTonal(
            onPressed: () {},
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Budget Plan',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const BmPill(label: 'Monthly', color: AppColors.lavender),
        ],
      ),
    );
  }
}

class _PlanSummaryCard extends StatelessWidget {
  const _PlanSummaryCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        children: const <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'May 2026 | Monthly Budget',
                  style: TextStyle(
                    color: AppColors.lavender,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text('Total envelope: Rs 60,000', style: AppTextStyles.caption),
              ],
            ),
          ),
          Icon(Icons.edit_rounded, color: AppColors.lavender, size: 20),
        ],
      ),
    );
  }
}

class _UnallocatedCard extends StatelessWidget {
  const _UnallocatedCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.1),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Unallocated', style: AppTextStyles.body),
            Text(
              'Rs 21,500',
              style: TextStyle(
                color: AppColors.success,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AllocationList extends StatelessWidget {
  const _AllocationList();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: const <Widget>[
          _AllocationRow(
            icon: Icons.restaurant_rounded,
            color: AppColors.danger,
            name: 'Dining',
            alert: 'Alert at 80%',
            amount: '10,000',
          ),
          _AllocationRow(
            icon: Icons.shopping_cart_rounded,
            color: AppColors.success,
            name: 'Groceries',
            alert: 'Alert at 80%',
            amount: '10,000',
          ),
          _AllocationRow(
            icon: Icons.directions_car_rounded,
            color: AppColors.lavender,
            name: 'Transport',
            alert: 'Alert at 75%',
            amount: '8,500',
          ),
          _AllocationRow(
            icon: Icons.lightbulb_rounded,
            color: Color(0xFF93C5FD),
            name: 'Utilities',
            alert: 'Alert at 90%',
            amount: '10,000',
            last: true,
          ),
        ],
      ),
    );
  }
}

class _AllocationRow extends StatelessWidget {
  const _AllocationRow({
    required this.icon,
    required this.color,
    required this.name,
    required this.alert,
    required this.amount,
    this.last = false,
  });

  final IconData icon;
  final Color color;
  final String name;
  final String alert;
  final String amount;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(icon, color: color, size: 18),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    name,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(alert, style: AppTextStyles.caption),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.field,
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Text(
                  'Rs $amount',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddCategoryButton extends StatelessWidget {
  const _AddCategoryButton();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(
          color: AppColors.brand.withValues(alpha: 0.35),
          style: BorderStyle.solid,
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(Icons.add_rounded, color: AppColors.brand, size: 18),
            SizedBox(width: 6),
            Text(
              'Add category',
              style: TextStyle(
                color: AppColors.lavender,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThresholdNote extends StatelessWidget {
  const _ThresholdNote();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const <Widget>[
          Icon(Icons.info_outline_rounded, color: Color(0xFFFCD34D), size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Alert threshold triggers a notification when spending reaches that percent of your allocation.',
              style: AppTextStyles.caption,
            ),
          ),
        ],
      ),
    );
  }
}
