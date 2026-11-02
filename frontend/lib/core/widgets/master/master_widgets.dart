import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/theme/bm_text_styles.dart';
import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/ui/coming_soon.dart';
import 'package:budgetme/core/widgets/buttons/bm_tap.dart';
import 'package:budgetme/core/widgets/display/bm_card.dart';
import 'package:budgetme/core/widgets/layout/bm_page.dart';
import 'package:budgetme/core/widgets/navigation/bm_bottom_nav.dart';
import 'package:flutter/material.dart';

class MasterPageShell extends StatelessWidget {
  const MasterPageShell({
    required this.title,
    required this.children,
    this.subtitle,
    this.trailing,
    this.bottom,
    this.showBottomNav = false,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;
  final Widget? bottom;

  /// Show the app bottom navigation (for pages that are one of its tabs, e.g. Groups).
  final bool showBottomNav;

  @override
  Widget build(BuildContext context) {
    return BmPage(
      bottomNavigationBar: showBottomNav ? const BmBottomNav() : null,
      body: Column(
        children: <Widget>[
          BmPageHeader(
            title: title,
            subtitle: subtitle,
            actions: <Widget>[if (trailing != null) trailing!],
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
          ),
          if (bottom != null) bottom!,
        ],
      ),
    );
  }
}

class MasterSectionLabel extends StatelessWidget {
  const MasterSectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: context.bm.textTertiary,
          fontSize: 11,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// Segmented toggle. Without [onChanged], tapping a non-selected segment shows the labelled "coming soon" message
/// (the view behind it is not built yet) and the selection stays put.
class MasterToggle extends StatelessWidget {
  const MasterToggle({
    required this.items,
    this.selectedIndex = 0,
    this.onChanged,
    super.key,
  });

  final List<String> items;
  final int selectedIndex;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.bm.field,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: items.asMap().entries.map((entry) {
          final bool selected = entry.key == selectedIndex;
          return Expanded(
            child: Semantics(
              selected: selected,
              inMutuallyExclusiveGroup: true,
              child: BmTap(
                label: entry.value,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () {
                  if (selected) return;
                  if (onChanged != null) {
                    onChanged!(entry.key);
                  } else {
                    showComingSoon(context, '${entry.value} view');
                  }
                },
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(4),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? context.bm.brand : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    entry.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected
                          ? context.bm.onBrand
                          : context.bm.textTertiary,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class MasterIconRow extends StatelessWidget {
  const MasterIconRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.last = false,
    this.comingSoon,
    super.key,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final bool last;

  /// When set, the row is tappable and shows this labelled "coming soon" message.
  final String? comingSoon;

  @override
  Widget build(BuildContext context) {
    final row = DecoratedBox(
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: context.bm.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: <Widget>[
            DecoratedBox(
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(icon, color: context.bm.glyphOn(color), size: 21),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      color: context.bm.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: context.bmText.caption),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
    if (comingSoon == null) {
      return row;
    }
    return ComingSoonTap(
      label: comingSoon!,
      borderRadius: BorderRadius.zero,
      child: SizedBox(width: double.infinity, child: row),
    );
  }
}

class MasterStatGrid extends StatelessWidget {
  const MasterStatGrid({
    required this.stats,
    super.key,
  });

  final List<MasterStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: stats
          .map(
            (stat) => Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: stat == stats.last ? 0 : 8,
                ),
                child: BmCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  child: Column(
                    children: <Widget>[
                      Text(stat.label, style: context.bmText.caption),
                      const SizedBox(height: 4),
                      Text(
                        stat.value,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: context.bm.legible(stat.color),
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class MasterStat {
  const MasterStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;
}
