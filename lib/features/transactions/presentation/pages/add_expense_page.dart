import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/layout/bm_screen.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AddExpensePage extends StatelessWidget {
  const AddExpensePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BmScreen(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          _TopBar(onClose: () => context.go('/home')),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const <Widget>[
                  _TypeToggle(),
                  SizedBox(height: 16),
                  _AmountCard(),
                  SizedBox(height: 16),
                  Text('Category', style: AppTextStyles.sectionTitle),
                  SizedBox(height: 10),
                  _CategoryPicker(),
                  SizedBox(height: 18),
                  _InputBox(
                      label: 'Description',
                      icon: Icons.edit_rounded,
                      value: 'Pizza Palace'),
                  SizedBox(height: 12),
                  _InputBox(
                      label: 'Date',
                      icon: Icons.calendar_month_rounded,
                      value: 'Today, 28 May 2026'),
                  SizedBox(height: 12),
                  _InputBox(
                      label: 'Budget plan',
                      icon: Icons.bar_chart_rounded,
                      value: 'May 2026 | Monthly'),
                  SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Expanded(
                          child: _ActionBox(
                              icon: Icons.camera_alt_rounded,
                              label: 'Receipt')),
                      SizedBox(width: 10),
                      Expanded(
                          child: _ActionBox(
                              icon: Icons.refresh_rounded, label: 'Recurring')),
                    ],
                  ),
                  SizedBox(height: 16),
                  _BudgetWarning(),
                  SizedBox(height: 20),
                  BmButton(label: 'Save Expense'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.paddingOf(context).top + 8, 16, 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: <Widget>[
          IconButton.filledTonal(
              onPressed: onClose, icon: const Icon(Icons.close_rounded)),
          const SizedBox(width: 10),
          const Expanded(
              child: Text('Add Expense', style: AppTextStyles.sectionTitle)),
          const BmPill(label: 'May 2026', color: AppColors.lavender),
        ],
      ),
    );
  }
}

class _TypeToggle extends StatelessWidget {
  const _TypeToggle();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: const <Widget>[
          Expanded(child: _ToggleItem(label: 'Income')),
          Expanded(child: _ToggleItem(label: 'Expense', selected: true)),
        ],
      ),
    );
  }
}

class _ToggleItem extends StatelessWidget {
  const _ToggleItem({required this.label, this.selected = false});

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        color: selected ? AppColors.brand : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: selected ? Colors.white : AppColors.textTertiary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _AmountCard extends StatelessWidget {
  const _AmountCard();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.16),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const SizedBox(
        width: double.infinity,
        child: Padding(
          padding: EdgeInsets.all(18),
          child: Column(
            children: <Widget>[
              Text('Amount',
                  style: TextStyle(
                      color: AppColors.lavender, fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Text('Rs 680',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      fontWeight: FontWeight.w900)),
              SizedBox(height: 4),
              Text('Tap to edit', style: AppTextStyles.caption),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        _CategoryChip(
            icon: Icons.restaurant_rounded,
            label: 'Dining',
            color: AppColors.danger,
            selected: true),
        _CategoryChip(
            icon: Icons.shopping_cart_rounded,
            label: 'Grocery',
            color: AppColors.success),
        _CategoryChip(
            icon: Icons.directions_car_rounded,
            label: 'Transport',
            color: AppColors.lavender),
        _CategoryChip(
            icon: Icons.lightbulb_rounded,
            label: 'Utilities',
            color: Color(0xFF93C5FD)),
        _CategoryChip(
            icon: Icons.more_horiz_rounded,
            label: 'More',
            color: AppColors.textTertiary),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.icon,
    required this.label,
    required this.color,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            border: Border.all(
                color: selected ? color : AppColors.border,
                width: selected ? 1.5 : 1),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: SizedBox(
              width: 44, height: 44, child: Icon(icon, color: color, size: 22)),
        ),
        const SizedBox(height: 5),
        Text(label,
            style: TextStyle(
                color: selected ? color : AppColors.textTertiary,
                fontSize: 10,
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _InputBox extends StatelessWidget {
  const _InputBox(
      {required this.label, required this.icon, required this.value});

  final String label;
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: 6),
        BmCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: <Widget>[
              Icon(icon, color: AppColors.textTertiary, size: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(value, style: AppTextStyles.body)),
              const Icon(Icons.keyboard_arrow_down_rounded,
                  color: AppColors.textTertiary),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionBox extends StatelessWidget {
  const _ActionBox({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, color: AppColors.lavender, size: 20),
          const SizedBox(width: 8),
          Text(label, style: AppTextStyles.body),
        ],
      ),
    );
  }
}

class _BudgetWarning extends StatelessWidget {
  const _BudgetWarning();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.22)),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: const Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: <Widget>[
            Icon(Icons.warning_amber_rounded,
                color: Color(0xFFFCA5A5), size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'After this expense, Dining will reach 98% of its Rs 10,000 budget.',
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
