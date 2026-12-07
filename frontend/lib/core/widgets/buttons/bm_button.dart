import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/ui/coming_soon.dart';
import 'package:spenticals/core/theme/app_radius.dart';
import 'package:flutter/material.dart';

enum BmButtonVariant {
  primary,
  secondary,
  danger,
  ghost,
}

class BmButton extends StatelessWidget {
  const BmButton({
    required this.label,
    this.onPressed,
    this.icon,
    this.variant = BmButtonVariant.primary,
    this.fullWidth = true,
    this.loading = false,
    super.key,
  });

  final String label;

  /// Busy state (UX-THEME-4): not tappable, keeps full colour and shows a spinner before the label.
  final bool loading;
  final VoidCallback? onPressed;
  final IconData? icon;
  final BmButtonVariant variant;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final bool isPrimary = variant == BmButtonVariant.primary;
    final bool isDanger = variant == BmButtonVariant.danger;
    final bool isGhost = variant == BmButtonVariant.ghost;

    final Color background = switch (variant) {
      BmButtonVariant.primary => context.bm.brand,
      BmButtonVariant.secondary => Colors.transparent,
      BmButtonVariant.danger => context.bm.danger.withValues(alpha: 0.12),
      BmButtonVariant.ghost => Colors.transparent,
    };
    final Color foreground = isPrimary
        ? context.bm.onBrand
        : isDanger
            ? context.bm.dangerText
            : context.bm.textSecondary;

    final Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (loading) ...<Widget>[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
        if (icon != null) ...<Widget>[
          const SizedBox(width: 8),
          Icon(icon, size: 18),
        ],
      ],
    );

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: TextButton(
        onPressed: loading ? null : onPressed,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          // R4-4: disabled reads as disabled (half-strength fill, muted text); exempt from WCAG contrast.
          disabledBackgroundColor: loading
              ? background
              : (isPrimary
                  ? context.bm.brand.withValues(alpha: 0.35)
                  : context.bm.field
                      .withValues(alpha: context.bm.field.a * 0.5)),
          disabledForegroundColor: loading
              ? foreground
              : (isPrimary
                  ? context.bm.onBrand.withValues(alpha: 0.7)
                  : context.bm.textTertiary.withValues(alpha: 0.7)),
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: isPrimary || isGhost
                ? BorderSide.none
                : BorderSide(
                    color: isDanger
                        ? context.bm.danger.withValues(alpha: 0.25)
                        : (onPressed == null && !loading
                            ? context.bm.border
                            : context.bm.borderStrong),
                  ),
          ),
          // inherit the theme's font family (a bare TextStyle would fall back to the engine default)
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ) ??
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        child: content,
      ),
    );
  }
}

/// A [BmButton] for an action whose backend does not exist yet: tapping shows the labelled "coming soon" message
/// (never a silent no-op). Listed in `frontend/UI_PLACEHOLDERS.md`.
class BmComingSoonButton extends StatelessWidget {
  const BmComingSoonButton({
    required this.label,
    this.icon,
    this.variant = BmButtonVariant.primary,
    this.fullWidth = true,
    super.key,
  });

  final String label;
  final IconData? icon;
  final BmButtonVariant variant;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return BmButton(
      label: label,
      icon: icon,
      variant: variant,
      fullWidth: fullWidth,
      onPressed: () => showComingSoon(context, label),
    );
  }
}
