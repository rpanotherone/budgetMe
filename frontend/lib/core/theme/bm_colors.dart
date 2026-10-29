import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// Semantic accent tones used by data (categories, chart bars) instead of raw colours.
enum BmTone { brand, accent, success, danger, amber, info }

/// Colour ROLES for the whole app (CTO decision, THEME_DESIGN_DECISIONS.md). Widgets read these through
/// `context.bm`; they never use raw colours or `AppColors` (a guard test enforces it). Two instances exist:
/// [BmColors.dark] (values are exactly the pre-refactor `AppColors` values, so dark pixels do not change) and
/// [BmColors.light] (PROVISIONAL: not designed or approved yet and not wired to the UI).
@immutable
class BmColors extends ThemeExtension<BmColors> {
  const BmColors({
    required this.background,
    required this.backgroundGradientStart,
    required this.backgroundGradientEnd,
    required this.surface,
    required this.surfaceHigh,
    required this.card,
    required this.cardHigh,
    required this.field,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.onBrand,
    required this.brand,
    required this.brandDeep,
    required this.accent,
    required this.accentText,
    required this.amber,
    required this.amberText,
    required this.success,
    required this.successText,
    required this.danger,
    required this.dangerText,
    required this.info,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.scrim,
    required this.shadow,
    required this.chartPalette,
  });

  final Color background;
  final Color backgroundGradientStart;
  final Color backgroundGradientEnd;
  final Color surface;
  final Color surfaceHigh;
  final Color card;
  final Color cardHigh;
  final Color field;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color onBrand;
  final Color brand;
  final Color brandDeep;
  final Color accent;
  final Color accentText;
  final Color amber;
  final Color amberText;
  final Color success;
  final Color successText;
  final Color danger;
  final Color dangerText;
  final Color info;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color scrim;
  final Color shadow;

  /// Categorical colours for charts and pickers (reserved for the reports/dashboard modules).
  final List<Color> chartPalette;

  /// Today's dark palette. Do not change a value here without the owner's approval of a dark change.
  static const BmColors dark = BmColors(
    background: AppColors.midnight,
    backgroundGradientStart: Color(0xFF2A0F6E),
    backgroundGradientEnd: AppColors.midnight,
    surface: AppColors.surface,
    surfaceHigh: AppColors.surfaceHigh,
    card: AppColors.card,
    cardHigh: AppColors.cardHigh,
    field: AppColors.field,
    border: AppColors.border,
    borderStrong: Color(0x33FFFFFF),
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textTertiary: AppColors.textTertiary,
    onBrand: Colors.white,
    brand: AppColors.brand,
    brandDeep: AppColors.brandDeep,
    accent: AppColors.lavender,
    accentText: AppColors.lavender,
    amber: AppColors.amber,
    amberText: Color(0xFFFCD34D),
    success: AppColors.success,
    successText: Color(0xFF6EE7B7),
    danger: AppColors.danger,
    dangerText: Color(0xFFFCA5A5),
    info: Color(0xFF93C5FD),
    warningContainer: Color(0xFF3B2F0B),
    onWarningContainer: Color(0xFFFDE68A),
    scrim: Color(0x8A000000),
    shadow: Color(0xFF000000),
    chartPalette: <Color>[
      AppColors.brand,
      AppColors.success,
      AppColors.amber,
      AppColors.danger,
      Color(0xFF3B82F6),
      Color(0xFFEC4899),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
      Color(0xFF64748B),
    ],
  );

  /// PROVISIONAL placeholder so the light `ThemeData` builder is real and testable. These values are NOT a design:
  /// the approved UX-THEME token table replaces them (step 5), and until then the light theme is not wired to the
  /// UI (see `lightThemeApproved`).
  static const BmColors light = BmColors(
    background: Color(0xFFF7F5FF),
    backgroundGradientStart: Color(0xFFEDE7FF),
    backgroundGradientEnd: Color(0xFFF7F5FF),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF1EDFF),
    card: Color(0x0F1A1030),
    cardHigh: Color(0x1A1A1030),
    field: Color(0x0F1A1030),
    border: Color(0x1F1A1030),
    borderStrong: Color(0x331A1030),
    textPrimary: AppColors.midnight,
    textSecondary: Color(0xCC0F0A1E),
    textTertiary: Color(0xA30F0A1E),
    onBrand: Colors.white,
    brand: AppColors.brand,
    brandDeep: AppColors.brandDeep,
    accent: AppColors.lavender,
    accentText: Color(0xFF5B21B6),
    amber: AppColors.amber,
    amberText: Color(0xFFB45309),
    success: AppColors.success,
    successText: Color(0xFF047857),
    danger: AppColors.danger,
    dangerText: Color(0xFFB91C1C),
    info: Color(0xFF1D4ED8),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    scrim: Color(0x66000000),
    shadow: Color(0x330F0A1E),
    chartPalette: <Color>[
      AppColors.brand,
      AppColors.success,
      AppColors.amber,
      AppColors.danger,
      Color(0xFF3B82F6),
      Color(0xFFEC4899),
      Color(0xFF8B5CF6),
      Color(0xFF06B6D4),
      Color(0xFF64748B),
    ],
  );

  /// The colour for a [BmTone] on this theme.
  Color tone(BmTone t) => switch (t) {
        BmTone.brand => brand,
        BmTone.accent => accent,
        BmTone.success => success,
        BmTone.danger => danger,
        BmTone.amber => amber,
        BmTone.info => info,
      };

  /// WCAG contrast ratio of [fg] (composited over [bg] when translucent) against opaque [bg].
  static double contrastRatio(Color fg, Color bg) {
    final double l1 = Color.alphaBlend(fg, bg).computeLuminance();
    final double l2 = bg.computeLuminance();
    final double hi = l1 > l2 ? l1 : l2;
    final double lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// The least-adjusted variant of an accent colour that reads as NORMAL-SIZE TEXT (>= 4.5:1, WCAG AA) on this
  /// theme's worst-case card background. Plain accents like [danger] are only ~3.3-3.9:1 on dark cards, so use
  /// this for text and keep the raw colour for icons, fills and borders. Moves toward white on dark themes and
  /// toward the dark text colour on light themes.
  Color legible(Color c) {
    final Color bg = Color.alphaBlend(cardHigh, surface);
    final bool darkTheme = surface.computeLuminance() < 0.5;
    final Color toward = darkTheme ? Colors.white : textPrimary;
    for (int step = 0; step <= 10; step++) {
      final Color candidate = Color.lerp(c, toward, step / 10)!;
      if (contrastRatio(candidate, bg) >= 4.5) {
        return candidate;
      }
    }
    return toward;
  }

  @override
  BmColors copyWith({
    Color? background,
    Color? backgroundGradientStart,
    Color? backgroundGradientEnd,
    Color? surface,
    Color? surfaceHigh,
    Color? card,
    Color? cardHigh,
    Color? field,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? onBrand,
    Color? brand,
    Color? brandDeep,
    Color? accent,
    Color? accentText,
    Color? amber,
    Color? amberText,
    Color? success,
    Color? successText,
    Color? danger,
    Color? dangerText,
    Color? info,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? scrim,
    Color? shadow,
    List<Color>? chartPalette,
  }) {
    return BmColors(
      background: background ?? this.background,
      backgroundGradientStart:
          backgroundGradientStart ?? this.backgroundGradientStart,
      backgroundGradientEnd:
          backgroundGradientEnd ?? this.backgroundGradientEnd,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      card: card ?? this.card,
      cardHigh: cardHigh ?? this.cardHigh,
      field: field ?? this.field,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      onBrand: onBrand ?? this.onBrand,
      brand: brand ?? this.brand,
      brandDeep: brandDeep ?? this.brandDeep,
      accent: accent ?? this.accent,
      accentText: accentText ?? this.accentText,
      amber: amber ?? this.amber,
      amberText: amberText ?? this.amberText,
      success: success ?? this.success,
      successText: successText ?? this.successText,
      danger: danger ?? this.danger,
      dangerText: dangerText ?? this.dangerText,
      info: info ?? this.info,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      scrim: scrim ?? this.scrim,
      shadow: shadow ?? this.shadow,
      chartPalette: chartPalette ?? this.chartPalette,
    );
  }

  @override
  BmColors lerp(ThemeExtension<BmColors>? other, double t) {
    if (other is! BmColors) {
      return this;
    }
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return BmColors(
      background: l(background, other.background),
      backgroundGradientStart:
          l(backgroundGradientStart, other.backgroundGradientStart),
      backgroundGradientEnd:
          l(backgroundGradientEnd, other.backgroundGradientEnd),
      surface: l(surface, other.surface),
      surfaceHigh: l(surfaceHigh, other.surfaceHigh),
      card: l(card, other.card),
      cardHigh: l(cardHigh, other.cardHigh),
      field: l(field, other.field),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textTertiary: l(textTertiary, other.textTertiary),
      onBrand: l(onBrand, other.onBrand),
      brand: l(brand, other.brand),
      brandDeep: l(brandDeep, other.brandDeep),
      accent: l(accent, other.accent),
      accentText: l(accentText, other.accentText),
      amber: l(amber, other.amber),
      amberText: l(amberText, other.amberText),
      success: l(success, other.success),
      successText: l(successText, other.successText),
      danger: l(danger, other.danger),
      dangerText: l(dangerText, other.dangerText),
      info: l(info, other.info),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
      scrim: l(scrim, other.scrim),
      shadow: l(shadow, other.shadow),
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

/// `context.bm` - the current theme's colour roles. Falls back to the dark palette when no BudgetMe theme is
/// installed (for example a bare `MaterialApp` in an isolated widget test).
extension BmColorsContext on BuildContext {
  BmColors get bm => Theme.of(this).extension<BmColors>() ?? BmColors.dark;
}
