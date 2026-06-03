import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/widgets/buttons/bm_button.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/display/bm_pill.dart';
import 'package:budgetme/core/widgets/master/master_widgets.dart';
import 'package:flutter/material.dart';

class IconManagerPage extends StatelessWidget {
  const IconManagerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final icons = <IconData>[
      Icons.restaurant_rounded,
      Icons.delivery_dining_rounded,
      Icons.shopping_cart_rounded,
      Icons.directions_car_rounded,
      Icons.monitor_heart_rounded,
      Icons.home_rounded,
      Icons.business_rounded,
      Icons.flight_rounded,
      Icons.tv_rounded,
      Icons.menu_book_rounded,
      Icons.paid_rounded,
      Icons.card_giftcard_rounded,
    ];
    final colors = <Color>[
      AppColors.brand,
      AppColors.success,
      AppColors.amber,
      AppColors.danger,
      const Color(0xFF3B82F6),
      const Color(0xFFEC4899),
      const Color(0xFF8B5CF6),
      const Color(0xFF06B6D4),
      const Color(0xFF64748B),
    ];

    return MasterPageShell(
      title: 'Icon & Color Picker',
      children: <Widget>[
        const _PreviewCard(),
        const SizedBox(height: 12),
        const BmCard(
          child: Row(
            children: <Widget>[
              Icon(Icons.search_rounded, color: AppColors.textTertiary),
              SizedBox(width: 8),
              Text('Search icons...',
                  style: TextStyle(color: AppColors.textTertiary)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            BmPill(label: 'All', color: AppColors.brand),
            BmPill(label: 'Food', color: AppColors.textSecondary),
            BmPill(label: 'Finance', color: AppColors.textSecondary),
            BmPill(label: 'Transport', color: AppColors.textSecondary),
            BmPill(label: 'Home', color: AppColors.textSecondary),
          ],
        ),
        const MasterSectionLabel('Choose icon'),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: icons.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemBuilder: (context, index) {
            final bool selected = index == 0;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: selected ? AppColors.brand : AppColors.card,
                border: Border.all(
                  color: selected ? Colors.white : AppColors.border,
                  width: selected ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                icons[index],
                color: selected ? Colors.white : AppColors.textSecondary,
                size: 20,
              ),
            );
          },
        ),
        const MasterSectionLabel('Choose color'),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: colors
              .asMap()
              .entries
              .map(
                (entry) => Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: entry.value,
                    border: Border.all(
                      color: entry.key == 0 ? Colors.white : AppColors.border,
                      width: entry.key == 0 ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
              )
              .toList()
            ..add(
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.card,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                ),
                child: const Icon(Icons.add_rounded,
                    color: AppColors.textTertiary),
              ),
            ),
        ),
        const SizedBox(height: 18),
        const BmButton(label: 'Apply to Category'),
      ],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard();

  @override
  Widget build(BuildContext context) {
    return BmCard(
      child: Row(
        children: const <Widget>[
          CircleAvatar(
            radius: 24,
            backgroundColor: AppColors.brand,
            child: Icon(Icons.restaurant_rounded, color: Colors.white),
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Dining Out',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w900)),
                Text('Selected: Kitchen icon | Brand purple',
                    style:
                        TextStyle(color: AppColors.textTertiary, fontSize: 11)),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: AppColors.success),
        ],
      ),
    );
  }
}
