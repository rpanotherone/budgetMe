import 'package:budgetme/core/theme/app_colors.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class BmNavDestination {
  const BmNavDestination(this.icon, this.label, this.route);

  final IconData icon;
  final String label;
  final String route;
}

const List<BmNavDestination> bmNavDestinations = <BmNavDestination>[
  BmNavDestination(Icons.home_rounded, 'Home', '/home'),
  BmNavDestination(Icons.bar_chart_rounded, 'Budget', '/budget-plan'),
  BmNavDestination(Icons.swap_horiz_rounded, 'Transactions', '/transactions'),
  BmNavDestination(Icons.groups_rounded, 'Groups', '/groups'),
  BmNavDestination(Icons.person_rounded, 'Profile', '/profile'),
];

/// Tab index owning [path] (a nav root, or a screen opened from it), or -1 when no tab owns it.
int navIndexForPath(String path) {
  if (path == '/add-expense') return 2;
  for (var i = 0; i < bmNavDestinations.length; i++) {
    if (path == bmNavDestinations[i].route) return i;
  }
  return -1;
}

/// Bottom navigation. The active tab is derived from the current route unless [activeIndex] is given.
class BmBottomNav extends StatelessWidget {
  const BmBottomNav({this.activeIndex, super.key});

  final int? activeIndex;

  int _resolve(BuildContext context) {
    if (activeIndex != null) return activeIndex!;
    final router = GoRouter.maybeOf(context);
    if (router == null) return -1;
    return navIndexForPath(router.routeInformationProvider.value.uri.path);
  }

  @override
  Widget build(BuildContext context) {
    final active = _resolve(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceHigh,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: <Widget>[
            for (var i = 0; i < bmNavDestinations.length; i++)
              Expanded(
                child: _NavButton(
                  item: bmNavDestinations[i],
                  active: i == active,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.active});

  final BmNavDestination item;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.lavender : AppColors.textTertiary;
    return Semantics(
      selected: active,
      child: BmTap(
        label: item.label,
        onTap: () => context.go(item.route),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(item.icon, color: color, size: 22),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
