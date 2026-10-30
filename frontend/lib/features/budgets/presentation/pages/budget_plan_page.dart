import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/time/clock.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:budgetme/core/widgets/progress/bm_step_indicator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class BudgetPlanPage extends StatelessWidget {
  const BudgetPlanPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BmPage(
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
                        children: <Widget>[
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
                            style: context.bmText.sectionTitle,
                          ),
                          SizedBox(height: 10),
                          _AllocationList(),
                          SizedBox(height: 12),
                          _AddCategoryButton(),
                          SizedBox(height: 12),
                          _ThresholdNote(),
                          SizedBox(height: 20),
                          BmComingSoonButton(label: 'Continue to Review'),
                          SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const BmBottomNav(),
        ],
      ),
    );
  }
}

class _BudgetHeader extends StatelessWidget {
  const _BudgetHeader();

  @override
  Widget build(BuildContext context) {
    return BmPageHeader(
      title: 'Budget Plan',
      actions: <Widget>[
        BmPill(label: 'Monthly', color: context.bm.accent),
        SizedBox(width: 8),
      ],
    );
  }
}

class _PlanSummaryCard extends ConsumerWidget {
  const _PlanSummaryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = monthYear(ref.watch(clockProvider)());
    return BmCard(
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '$month | Monthly Budget',
                  style: TextStyle(
                    color: context.bm.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text('Total envelope: ₹60,000', style: context.bmText.caption),
              ],
            ),
          ),
          ComingSoonTap(
            label: 'Edit plan',
            child: Icon(Icons.edit_rounded, color: context.bm.accent, size: 20),
          ),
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
        color: context.bm.success.withValues(alpha: 0.1),
        border: Border.all(color: context.bm.success.withValues(alpha: 0.25)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text('Unallocated', style: context.bmText.body),
            Text(
              '₹21,500',
              style: TextStyle(
                color: context.bm.success,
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
        children: <Widget>[
          _AllocationRow(
            icon: Icons.restaurant_rounded,
            color: context.bm.danger,
            name: 'Dining',
            alert: 'Alert at 80%',
            amount: '10,000',
          ),
          _AllocationRow(
            icon: Icons.shopping_cart_rounded,
            color: context.bm.success,
            name: 'Groceries',
            alert: 'Alert at 80%',
            amount: '10,000',
          ),
          _AllocationRow(
            icon: Icons.directions_car_rounded,
            color: context.bm.accent,
            name: 'Transport',
            alert: 'Alert at 75%',
            amount: '8,500',
          ),
          _AllocationRow(
            icon: Icons.lightbulb_rounded,
            color: context.bm.chartBlue,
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
        border:
            last ? null : Border(bottom: BorderSide(color: context.bm.border)),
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
                    style: TextStyle(
                      color: context.bm.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(alert, style: context.bmText.caption),
                ],
              ),
            ),
            ComingSoonTap(
              label: 'Edit $name allocation',
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: context.bm.field,
                  border: Border.all(color: context.bm.border),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Text(
                    '₹$amount',
                    style: TextStyle(
                      color: context.bm.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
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
    return ComingSoonTap(
      label: 'Add category',
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(
            color: context.bm.accentText.withValues(alpha: 0.6),
            style: BorderStyle.solid,
          ),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.add_rounded, color: context.bm.accentText, size: 18),
              SizedBox(width: 6),
              Text(
                'Add category',
                style: TextStyle(
                  color: context.bm.accentText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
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
        children: <Widget>[
          Icon(Icons.info_outline_rounded,
              color: context.bm.amberText, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Alert threshold triggers a notification when spending reaches that percent of your allocation.',
              style: context.bmText.caption,
            ),
          ),
        ],
      ),
    );
  }
}
