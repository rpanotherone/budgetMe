import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class BmNavDestination {
  const BmNavDestination(this.icon, this.label, this.route, [this.spokenLabel]);

  final IconData icon;

  /// Visible label.
  final String label;
  final String route;

  /// Screen-reader name when it differs from the visible (abbreviated) label.
  final String? spokenLabel;
}

/// v2 redesign (design/v2/Main): Home | Activity | (+ Add expense) | Budget | Recurring. The centre button is not a
/// destination; it pushes /add-expense.
const List<BmNavDestination> bmNavDestinations = <BmNavDestination>[
  BmNavDestination(Icons.home_rounded, 'Home', '/home'),
  BmNavDestination(Icons.receipt_long_rounded, 'Activity', '/transactions',
      'Activity, transactions'),
  BmNavDestination(
      Icons.pie_chart_rounded, 'Budget', '/budget-plan', 'Budget plan'),
  BmNavDestination(
      Icons.event_repeat_rounded, 'Recurring', '/recurring', 'Recurring bills'),
];

/// Index in [bmNavDestinations] before which the centre Add button sits.
const int bmNavAddSlot = 2;

/// Tab index owning [path] (a nav root, or a screen opened from it), or -1 when no tab owns it.
int navIndexForPath(String path) {
  if (path == '/add-expense') return 1;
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
      decoration: BoxDecoration(
        color: context.bm.surfaceHigh,
        border: Border(top: BorderSide(color: context.bm.border)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            for (var i = 0; i < bmNavDestinations.length; i++) ...<Widget>[
              if (i == bmNavAddSlot) const Expanded(child: _AddButton()),
              Expanded(
                child: _NavButton(
                  item: bmNavDestinations[i],
                  active: i == active,
                ),
              ),
            ],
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
    final color = active ? context.bm.accentText : context.bm.textSecondary;
    return Semantics(
      selected: active,
      child: BmTap(
        label: item.spokenLabel ?? item.label,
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

/// Raised centre "+" (56 px, radius 20, brand glow) that opens Add expense.
class _AddButton extends StatelessWidget {
  const _AddButton();

  @override
  Widget build(BuildContext context) {
    final bm = context.bm;
    // Kept inside the bar (no negative offset) so it never covers page content or footer buttons.
    return Center(
      heightFactor: 1,
      child: MergeSemantics(
        child: Semantics(
          label: 'Add expense',
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: bm.brand.withValues(alpha: 0.5),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: SizedBox(
              width: 56,
              height: 56,
              child: FloatingActionButton(
                heroTag: null,
                onPressed: () => context.push('/add-expense'),
                backgroundColor: bm.brand,
                foregroundColor: bm.onBrand,
                elevation: 0,
                focusElevation: 0,
                hoverElevation: 0,
                highlightElevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                child: const Icon(Icons.add_rounded, size: 28),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
