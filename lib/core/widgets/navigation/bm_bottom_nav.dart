import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class BmBottomNav extends StatelessWidget {
  const BmBottomNav({
    this.activeIndex = 4,
    super.key,
  });

  final int activeIndex;

  @override
  Widget build(BuildContext context) {
    final List<_NavItem> items = <_NavItem>[
      const _NavItem(Icons.home_rounded, 'Home', '/home'),
      const _NavItem(Icons.bar_chart_rounded, 'Plans', '/budget-plan'),
      const _NavItem(Icons.swap_horiz_rounded, 'Txns', '/transactions'),
      const _NavItem(Icons.groups_rounded, 'Groups', '/groups'),
      const _NavItem(Icons.person_rounded, 'Profile', '/profile'),
    ];

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceHigh,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: items.asMap().entries.map((entry) {
              final bool active = entry.key == activeIndex;
              return InkWell(
                onTap: entry.value.route == null
                    ? null
                    : () => context.go(entry.value.route!),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        entry.value.icon,
                        color:
                            active ? AppColors.brand : AppColors.textTertiary,
                        size: 22,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.value.label,
                        style: TextStyle(
                          color:
                              active ? AppColors.brand : AppColors.textTertiary,
                          fontSize: 10,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.icon, this.label, [this.route]);

  final IconData icon;
  final String label;
  final String? route;
}
