import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:flutter/material.dart';

/// Minimum interactive size (dp) for touch targets.
const double bmMinTapTarget = 48;

/// Accessible tappable wrapper: button semantics + label + ink + a >= 48dp hit area.
class BmTap extends StatelessWidget {
  const BmTap({
    required this.label,
    required this.onTap,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: borderRadius,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: bmMinTapTarget,
            minHeight: bmMinTapTarget,
          ),
          child: Center(widthFactor: 1, heightFactor: 1, child: child),
        ),
      ),
    );
  }
}

/// Icon-only action with a tooltip (also its accessible name) and a 48dp target.
class BmIconAction extends StatelessWidget {
  const BmIconAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Defaults to the theme's secondary text colour.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, color: color ?? context.bm.textSecondary),
      constraints: const BoxConstraints(
        minWidth: bmMinTapTarget,
        minHeight: bmMinTapTarget,
      ),
    );
  }
}

/// Wraps [child] in an accessible tap target that shows the labelled "coming soon" message. For controls whose
/// backend module does not exist yet (listed in `frontend/UI_PLACEHOLDERS.md`).
class ComingSoonTap extends StatelessWidget {
  const ComingSoonTap({
    required this.label,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    super.key,
  });

  /// Both the accessible name and the feature name in the message.
  final String label;
  final Widget child;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return BmTap(
      label: label,
      borderRadius: borderRadius,
      onTap: () => showComingSoon(context, label),
      child: child,
    );
  }
}
