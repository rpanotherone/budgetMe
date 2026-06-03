import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_text_styles.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MasterPageShell(
      title: 'Categories',
      trailing: const Icon(Icons.add_rounded, color: AppColors.textSecondary),
      children: const <Widget>[
        MasterToggle(items: <String>['All', 'Expense', 'Income', 'Custom']),
        MasterSectionLabel('Food & dining'),
        _CategoryTree(),
        MasterSectionLabel('Transport'),
        _TransportTree(),
        MasterSectionLabel('Add category'),
        _AddCategoryPreview(),
        SizedBox(height: 12),
        BmButton(label: 'Save Category'),
      ],
    );
  }
}

class _CategoryTree extends StatelessWidget {
  const _CategoryTree();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: const <Widget>[
          MasterIconRow(
              icon: Icons.restaurant_rounded,
              color: AppColors.danger,
              title: 'Dining Out',
              subtitle: '12 transactions | May',
              trailing: Icon(Icons.chevron_right_rounded,
                  color: AppColors.textTertiary)),
          Padding(
            padding: EdgeInsets.only(left: 24),
            child: MasterIconRow(
                icon: Icons.local_dining_rounded,
                color: AppColors.danger,
                title: 'Restaurants',
                subtitle: '8 txns',
                trailing: BmPill(label: 'Rs 7,200', color: AppColors.danger)),
          ),
          Padding(
            padding: EdgeInsets.only(left: 24),
            child: MasterIconRow(
                icon: Icons.delivery_dining_rounded,
                color: AppColors.danger,
                title: 'Food Delivery',
                subtitle: '4 txns',
                trailing: BmPill(label: 'Rs 2,000', color: AppColors.danger),
                last: true),
          ),
        ],
      ),
    );
  }
}

class _TransportTree extends StatelessWidget {
  const _TransportTree();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: const <Widget>[
          MasterIconRow(
              icon: Icons.directions_car_rounded,
              color: AppColors.lavender,
              title: 'Transport',
              subtitle: '6 transactions',
              trailing: Icon(Icons.chevron_right_rounded,
                  color: AppColors.textTertiary)),
          Padding(
            padding: EdgeInsets.only(left: 24),
            child: MasterIconRow(
                icon: Icons.local_gas_station_rounded,
                color: AppColors.lavender,
                title: 'Fuel',
                subtitle: 'Monthly fuel spend',
                trailing: BmPill(label: 'Rs 4,800', color: AppColors.lavender),
                last: true),
          ),
        ],
      ),
    );
  }
}

class _AddCategoryPreview extends StatelessWidget {
  const _AddCategoryPreview();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Column(
        children: const <Widget>[
          _InputLike(icon: Icons.edit_rounded, text: 'Category name...'),
          SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                  child:
                      _InputLike(icon: Icons.palette_rounded, text: 'Color')),
              SizedBox(width: 8),
              Expanded(
                  child: _InputLike(
                      icon: Icons.emoji_emotions_rounded, text: 'Icon')),
            ],
          ),
          SizedBox(height: 8),
          _InputLike(icon: Icons.account_tree_rounded, text: 'Parent category'),
        ],
      ),
    );
  }
}

class _InputLike extends StatelessWidget {
  const _InputLike({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return BmCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      child: Row(
        children: <Widget>[
          Icon(icon, color: AppColors.textTertiary, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: AppTextStyles.caption)),
        ],
      ),
    );
  }
}
