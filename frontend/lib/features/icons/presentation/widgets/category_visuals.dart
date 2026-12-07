import 'package:spenticals/core/theme/app_radius.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/category_colors.dart';
import 'package:spenticals/core/widgets/buttons/bm_tap.dart';
import 'package:spenticals/features/icons/data/category_icons.dart';
import 'package:flutter/material.dart';

/// Neutral tile colour for a category without a (valid) colour: the secondary text role of the theme.
Color categoryColorOrNeutral(BuildContext context, String? hex) =>
    colorFromHex(hex) ?? context.bm.textSecondary;

/// The icon tile of a category: its glyph on a tint of its colour. Unknown or missing icon and colour fall back to
/// a neutral look, never an error.
class CategoryGlyph extends StatelessWidget {
  const CategoryGlyph({
    required this.icon,
    required this.color,
    this.size = 38,
    this.dim = false,
    super.key,
  });

  /// Backend icon key.
  final String? icon;

  /// Backend `#RRGGBB`.
  final String? color;
  final double size;

  /// Hidden categories: a fainter tile (the text beside it stays at full contrast).
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final base = categoryColorOrNeutral(context, color);
    return ExcludeSemantics(
      child: Opacity(
        opacity: dim ? 0.55 : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: base.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(categoryIcon(icon),
                color: context.bm.legible(base), size: size * 0.55),
          ),
        ),
      ),
    );
  }
}

/// Colour swatches (the strict `#RRGGBB` palette values). A colour that is not in the palette (a custom one saved
/// elsewhere) is shown as one extra selected swatch so it is not lost silently.
class CategoryColorPicker extends StatelessWidget {
  const CategoryColorPicker({
    required this.selected,
    required this.onChanged,
    super.key,
  });

  /// Stored colour, or null.
  final String? selected;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final current = canonicalHex(selected);
    final options = <CategoryColorOption>[
      ...categoryColorOptions,
      if (current != null && categoryColorOptions.every((o) => o.hex != current))
        CategoryColorOption(current, 'Custom colour'),
    ];
    return Semantics(
      container: true,
      label: 'Colour',
      child: Wrap(
        children: <Widget>[
          for (final o in options)
            Semantics(
              selected: o.hex == current,
              inMutuallyExclusiveGroup: true,
              child: BmTap(
                label: o.hex == current ? '${o.name}, selected' : o.name,
                onTap: onChanged == null ? null : () => onChanged!(o.hex),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox(
                  width: bmMinTapTarget,
                  height: bmMinTapTarget,
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colorFromHex(o.hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: o.hex == current
                              ? context.bm.textPrimary
                              : context.bm.border,
                          width: o.hex == current ? 3 : 1,
                        ),
                      ),
                      child: o.hex == current
                          ? Icon(Icons.check_rounded,
                              size: 18, color: context.bm.background)
                          : null,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The icons the backend accepts, as a wrap of 48 dp tiles; [query] filters by label.
class CategoryIconPicker extends StatelessWidget {
  const CategoryIconPicker({
    required this.selected,
    required this.onChanged,
    this.query = '',
    super.key,
  });

  /// Stored icon key, or null.
  final String? selected;
  final ValueChanged<String>? onChanged;
  final String query;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    final shown = <CategoryIconOption>[
      for (final o in categoryIconOptions)
        if (q.isEmpty ||
            o.label.toLowerCase().contains(q) ||
            o.key.replaceAll('_', ' ').contains(q))
          o,
    ];
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text('No icon matches "${query.trim()}".',
            style: TextStyle(color: context.bm.textSecondary, fontSize: 13)),
      );
    }
    return Semantics(
      container: true,
      label: 'Icon',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: <Widget>[
          for (final o in shown)
            Semantics(
              selected: o.key == selected,
              inMutuallyExclusiveGroup: true,
              child: BmTap(
                label: o.key == selected
                    ? '${o.label} icon, selected'
                    : '${o.label} icon',
                onTap: onChanged == null ? null : () => onChanged!(o.key),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: o.key == selected
                        ? context.bm.brand
                        : context.bm.card,
                    border: Border.all(
                      color: o.key == selected
                          ? context.bm.onBrand
                          : context.bm.border,
                      width: o.key == selected ? 2 : 1,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: SizedBox(
                    width: bmMinTapTarget,
                    height: bmMinTapTarget,
                    child: Icon(
                      o.icon,
                      size: 22,
                      color: o.key == selected
                          ? context.bm.onBrand
                          : context.bm.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
