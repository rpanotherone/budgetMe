import 'package:flutter/material.dart';

/// Semantic accent tones used by data (categories, chart bars) instead of raw colours.
enum BmTone { brand, accent, success, danger, amber, blue }

/// Colour ROLES for the whole app (CTO decision, THEME_DESIGN_DECISIONS.md; values from the approved UX-THEME-1 v1
/// token table, `design/theme/roles.js`). Widgets read these through `context.bm`; they never use raw colours or
/// `AppColors` (a guard test enforces it).
///
/// [BmColors.dark] equals the pre-refactor dark values exactly (verified by the dark golden tests). Two roles are
/// `chartBlue` (approved, UX-THEME-9) is the first member of the chart palette. No role outside the approved
/// design table is defined.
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
    required this.scrim,
    required this.shadow,
    required this.focusRing,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.brandContainer,
    required this.brandContainerBorder,
    required this.chartBlue,
    required this.chartPalette,
  });

  /// Scaffold colour behind everything (scaffoldBackgroundColor), web body / theme-color. Light: lavender tint from the brand sheet (tile.light #F4F0FF).
  final Color background;

  /// Top-left gradient stop of BmScreen(gradient) and of the Home/Profile header gradients (today raw Color(0xFF2A0F6E)). Light: soft lavender wash.
  final Color backgroundGradientStart;

  /// Bottom-right gradient stop of BmScreen(gradient) at stop 0.62. Header gradients end on `surface`.
  final Color backgroundGradientEnd;

  /// Page base of most pages (Scaffold backgroundColor in Home, Profile, Master pages; BmScreen base).
  final Color surface;

  /// Raised surfaces: BmBottomNav, dialogs, bottom sheets. Light: the only surface that is pure white; never a page background.
  final Color surfaceHigh;

  /// BmCard fill, profile stats strip, avatar chips. Dark = 8% white veil over surface; light = opaque white + border + shadow.
  final Color card;

  /// Raised / selected / pressed card state, selected radio row. Light: the brand-light #EEE8FF family from the phase-1 assets.
  final Color cardHigh;

  /// Text-field fill (InputDecorationTheme.fillColor), empty OTP box, inset tracks.
  final Color field;

  /// Decorative hairlines: card outline, list dividers, nav top border. NOT an input boundary (see borderStrong).
  final Color border;

  /// Boundaries that identify a control: input outline, OTP box, outlined button, radio circle, unselected switch. 3:1 required. Dark value = today (pixel-identical) and FAILS 3:1 (finding D-1).
  final Color borderStrong;

  /// Titles, amounts, strong body text, input text. Light = brand midnight, not pure black.
  final Color textPrimary;

  /// Body text, labels, secondary-button text, icons next to text.
  final Color textSecondary;

  /// Captions, hints, placeholders, inactive nav, section labels (10-12 px, so 4.5:1 is required).
  final Color textTertiary;

  /// Text/icons on brand and brandDeep fills (primary button, FAB, selected segment, step circles).
  final Color onBrand;

  /// BRAND (fixed). Primary fills, FAB, active nav icon, focused-field border, selected radio. Not body text in dark (3.1:1).
  final Color brand;

  /// BRAND secondary (fixed, AppColors.brandDeep). Gradient / pressed-primary companion.
  final Color brandDeep;

  /// BRAND lavender (fixed). Fill/graphic only in light (icon tiles, tints, chart). Text use goes through accentText.
  final Color accent;

  /// Lavender usable as TEXT / icon: active step label, pill text, links. Light = derived violet.
  final Color accentText;

  /// Amber as FILL / graphic: progress bar, icons, OTP active border, pill-tint base. Dark = brand amber; light = derived (brand amber is 2.0:1 on the page).
  final Color amber;

  /// Amber as TEXT: warning banner, over-budget label, pill text. Dark = #FCD34D (already used raw in 10 places); light = derived.
  final Color amberText;

  /// Green fill / graphic: income icon, switch track, pill-tint base. Light = derived (10B981 is 2.4:1).
  final Color success;

  /// Green as TEXT: income amounts, Verified pill. Dark = #6EE7B7 (already raw in 5 places).
  final Color successText;

  /// Red fill / graphic: error borders, danger-button tint base, notification dot. Same hex in both themes (3.2:1 or better on every light surface).
  final Color danger;

  /// Red as TEXT: error messages, expense amounts, Sign Out label. Dark = #FCA5A5 (already raw in 9 places).
  final Color dangerText;

  /// Modal barrier behind dialogs and bottom sheets (dark = Material default black54).
  final Color scrim;

  /// Elevation shadow of BmCard / raised surfaces. Dark has no card shadow today (alpha 0 = pixel-identical); light uses a purple-tinted shadow.
  final Color shadow;

  /// NEW ROLE (proposed): 2 px keyboard-focus ring with 2 px offset on buttons, tiles, radios, nav items (web/desktop). Needed because brand is only 2.6-3.1:1 on dark surfaces. Dark has no custom focus ring today, so nothing existing changes.
  final Color focusRing;

  /// NEW ROLE (proposed): offline / warning banner fill (today raw Color(0xFF3B2F0B) in register_page; sync_status uses amber 20%). Needed so the banner has a role instead of an inline colour.
  final Color warningContainer;

  /// NEW ROLE (proposed): text on warningContainer (today raw Color(0xFFFDE68A)). The banner border and icon use amberText.
  final Color onWarningContainer;

  /// NEW ROLE (proposed): Home budget-summary card fill (today brand at 30 %). Light needs a much weaker tint: brand 30 % under dark text fails AA for the caption. Same brand hex, different alpha.
  final Color brandContainer;

  /// NEW ROLE (proposed): outline of the summary card (today brand at 40 %). Decorative.
  final Color brandContainerBorder;

  /// Blue accent used by data (Utilities category); not in the designer table (extra role, proposed).
  final Color chartBlue;

  /// Categorical colours for charts and pickers.
  final List<Color> chartPalette;

  /// The category colours the Categories API stores (strict `#RRGGBB`): the theme independent members of the chart
  /// palette (everything but `chartBlue`, index 0), in palette order. Kept next to the palette so a test can prove they
  /// agree. docs/categories/CATEGORIES_API.md, `CategoryColors.PALETTE` on the backend.
  static const List<String> categoryHexPalette = <String>[
    '#6C2EFA',
    '#10B981',
    '#F59E0B',
    '#EF4444',
    '#3B82F6',
    '#EC4899',
    '#8B5CF6',
    '#06B6D4',
    '#64748B',
  ];

  static const List<Color> _chartDark = <Color>[
    Color(0xFF93C5FD), // chartBlue
    Color(0xFF6C2EFA),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFF06B6D4),
    Color(0xFF64748B),
  ];

  static const List<Color> _chartLight = <Color>[
    Color(0xFF1D4ED8), // chartBlue (derived: blue-300 is 1.8:1 on white)
    Color(0xFF6C2EFA),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
    Color(0xFF06B6D4),
    Color(0xFF64748B),
  ];

  /// Dark palette: exactly the previous values.
  static const BmColors dark = BmColors(
    background: Color(0xFF0F0A1E),
    backgroundGradientStart: Color(0xFF2A0F6E),
    backgroundGradientEnd: Color(0xFF0F0A1E),
    surface: Color(0xFF1A1030),
    surfaceHigh: Color(0xFF251840),
    card: Color(0x14FFFFFF),
    cardHigh: Color(0x21FFFFFF),
    field: Color(0x1AFFFFFF),
    border: Color(0x1FFFFFFF),
    // Dark a11y v1.1 (D-1): control boundaries white 38% (3:1+); was 12% (1.4:1).
    borderStrong: Color(0x61FFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xC7FFFFFF),
    // R3-4: white 70% (was 58%) so small text keeps 4.5:1 on cards and tints.
    textTertiary: Color(0xB3FFFFFF),
    onBrand: Color(0xFFFFFFFF),
    brand: Color(0xFF6C2EFA),
    brandDeep: Color(0xFF4F46E5),
    accent: Color(0xFFA78BFA),
    accentText: Color(0xFFA78BFA),
    amber: Color(0xFFF59E0B),
    amberText: Color(0xFFFCD34D),
    success: Color(0xFF10B981),
    successText: Color(0xFF6EE7B7),
    danger: Color(0xFFEF4444),
    dangerText: Color(0xFFFCA5A5),
    scrim: Color(0x8A000000),
    shadow: Color(0x00000000),
    focusRing: Color(0xFFA78BFA),
    warningContainer: Color(0xFF3B2F0B),
    onWarningContainer: Color(0xFFFDE68A),
    // Float alphas (0.30 / 0.40 / 0.22) exactly as the pre-refactor code used (`withValues(alpha:)`), so dark pixels match.
    brandContainer: Color.from(
        alpha: 0.3, red: 108 / 255, green: 46 / 255, blue: 250 / 255),
    brandContainerBorder: Color.from(
        alpha: 0.4, red: 108 / 255, green: 46 / 255, blue: 250 / 255),
    chartBlue: Color(0xFF93C5FD),
    chartPalette: _chartDark,
  );

  /// Light palette: the approved UX-THEME-1 v1 values (derived shades are not brand-hex changes).
  static const BmColors light = BmColors(
    background: Color(0xFFF4F0FF),
    backgroundGradientStart: Color(0xFFE4DAFF),
    backgroundGradientEnd: Color(0xFFF4F0FF),
    surface: Color(0xFFF8F6FF),
    surfaceHigh: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    cardHigh: Color(0xFFEFE9FF),
    field: Color(0xFFECE7FA),
    border: Color(0xFFE2DBF3),
    borderStrong: Color(0xFF837CA0),
    textPrimary: Color(0xFF0F0A1E),
    textSecondary: Color(0xFF34304D),
    textTertiary: Color(0xFF443F60),
    onBrand: Color(0xFFFFFFFF),
    brand: Color(0xFF6C2EFA),
    brandDeep: Color(0xFF4F46E5),
    accent: Color(0xFFA78BFA),
    accentText: Color(0xFF5B21D9),
    amber: Color(0xFFC2620A),
    amberText: Color(0xFF92400E),
    success: Color(0xFF059669),
    successText: Color(0xFF065F46),
    danger: Color(0xFFEF4444),
    dangerText: Color(0xFFA31B1B),
    scrim: Color(0x7A0F0A1E),
    shadow: Color(0x1F2E146E),
    focusRing: Color(0xFF5B21D9),
    warningContainer: Color(0xFFFEF3C7),
    onWarningContainer: Color(0xFF78350F),
    brandContainer: Color(0x146C2EFA),
    brandContainerBorder: Color(0x3D6C2EFA),
    chartBlue: Color(0xFF1D4ED8),
    chartPalette: _chartLight,
  );

  /// The colour for a [BmTone] on this theme.
  Color tone(BmTone t) => switch (t) {
        BmTone.brand => brand,
        BmTone.accent => accent,
        BmTone.success => success,
        BmTone.danger => danger,
        BmTone.amber => amber,
        BmTone.blue => chartBlue,
      };

  /// Colour for a GLYPH (icon) drawn on a tile tinted with [t] at 18%: the graphic role on dark (unchanged), the
  /// *Text role on light, because the graphic roles are only 2.1-2.9:1 on their own tint there (glyph tone rule).
  Color glyph(BmTone t) {
    if (surface.computeLuminance() < 0.5) {
      return tone(t);
    }
    return switch (t) {
      BmTone.brand => brand,
      BmTone.accent => accentText,
      BmTone.success => successText,
      BmTone.danger => dangerText,
      BmTone.amber => amberText,
      BmTone.blue => chartBlue,
    };
  }

  /// [glyph] for a tile tint given as a raw graphic role colour (settings/master/notification tiles pass colours,
  /// not tones). Colours that are not one of the tinted roles are returned unchanged.
  Color glyphOn(Color tint) {
    for (final t in BmTone.values) {
      if (tone(t) == tint) return glyph(t);
    }
    return tint;
  }

  /// WCAG contrast ratio of [fg] (composited over [bg] when translucent) against opaque [bg].
  static double contrastRatio(Color fg, Color bg) {
    final double l1 = Color.alphaBlend(fg, bg).computeLuminance();
    final double l2 = bg.computeLuminance();
    final double hi = l1 > l2 ? l1 : l2;
    final double lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// The least-adjusted variant of an accent colour that reads as NORMAL-SIZE TEXT (>= 4.5:1, WCAG AA) on this
  /// theme's worst-case card background. Moves toward white on dark themes and toward the dark text colour on
  /// light themes. Prefer the dedicated *Text roles; this is for data-driven colours.
  Color legible(Color c) {
    final Color bg = Color.alphaBlend(cardHigh, surface);
    final bool darkTheme = surface.computeLuminance() < 0.5;
    final Color toward = darkTheme ? const Color(0xFFFFFFFF) : textPrimary;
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
    Color? scrim,
    Color? shadow,
    Color? focusRing,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? brandContainer,
    Color? brandContainerBorder,
    Color? chartBlue,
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
      scrim: scrim ?? this.scrim,
      shadow: shadow ?? this.shadow,
      focusRing: focusRing ?? this.focusRing,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      brandContainer: brandContainer ?? this.brandContainer,
      brandContainerBorder: brandContainerBorder ?? this.brandContainerBorder,
      chartBlue: chartBlue ?? this.chartBlue,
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
      scrim: l(scrim, other.scrim),
      shadow: l(shadow, other.shadow),
      focusRing: l(focusRing, other.focusRing),
      warningContainer: l(warningContainer, other.warningContainer),
      onWarningContainer: l(onWarningContainer, other.onWarningContainer),
      brandContainer: l(brandContainer, other.brandContainer),
      brandContainerBorder: l(brandContainerBorder, other.brandContainerBorder),
      chartBlue: l(chartBlue, other.chartBlue),
      chartPalette: t < 0.5 ? chartPalette : other.chartPalette,
    );
  }
}

/// `context.bm` - the current theme's colour roles. Falls back to the dark palette when no Spenticals theme is
/// installed (for example a bare `MaterialApp` in an isolated widget test).
extension BmColorsContext on BuildContext {
  BmColors get bm => Theme.of(this).extension<BmColors>() ?? BmColors.dark;
}
