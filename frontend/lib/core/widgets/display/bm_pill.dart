import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

class BmPill extends StatelessWidget {
  const BmPill({
    required this.label,
    required this.color,
    this.icon,
    super.key,
  });

  final String label;
  final Color color;
  final IconData? icon;

  /// Label colour by role: danger/success/amber pills use their *Text roles (D-4); accent/brand pills use
  /// textPrimary on dark (D-7: the icon keeps the lavender) and accentText on light; anything else is made legible.
  Color _labelColor(BuildContext context) {
    final c = context.bm;
    if (color == c.danger) return c.dangerText;
    if (color == c.success) return c.successText;
    if (color == c.amber) return c.amberText;
    if (color == c.brand || color == c.accent) {
      return Theme.of(context).brightness == Brightness.dark
          ? c.textPrimary
          : c.accentText;
    }
    return c.legible(color);
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        // R3-4: lighter tint (was 18%) so the *Text label keeps 4.5:1 on tinted cards too.
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(
                icon,
                size: 13,
                color: color == context.bm.brand
                    ? context.bm.glyph(BmTone.accent)
                    : context.bm.glyphOn(color),
              ),
              const SizedBox(width: 4),
            ],
            // Flexible + ellipsis: at large text on narrow screens the pill shrinks instead of overflowing (R2-1).
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _labelColor(context),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
