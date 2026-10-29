import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

/// Flip to true only when the UX-THEME light designs are APPROVED and `BmColors.light` holds the approved token
/// table. Until then the light theme exists (so it can be built and tested) but is never selected by the app.
const bool lightThemeApproved = false;

/// The dark theme. Its Material [ColorScheme] is kept exactly equal to the pre-refactor one
/// (`ColorScheme.fromSeed` from the brand colour on the dark surface) so that Material widgets (dialogs, switches,
/// pickers, snack bars) do not change a pixel; the explicit per-role scheme arrives with the approved light design.
ThemeData buildDarkTheme() {
  const BmColors c = BmColors.dark;
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: c.brand,
    brightness: Brightness.dark,
    surface: c.surface,
  );
  return buildTheme(c, scheme, Brightness.dark);
}

/// The light theme builder. PROVISIONAL palette (see [BmColors.light]); not wired to the UI yet.
ThemeData buildLightTheme() {
  const BmColors c = BmColors.light;
  final ColorScheme scheme = ColorScheme(
    brightness: Brightness.light,
    primary: c.brand,
    onPrimary: c.onBrand,
    secondary: c.accent,
    onSecondary: c.textPrimary,
    error: c.danger,
    onError: c.onBrand,
    surface: c.surface,
    onSurface: c.textPrimary,
    outline: c.border,
  );
  return buildTheme(c, scheme, Brightness.light);
}

/// One builder for both themes so shape, typography and input rules are shared; only colours differ.
ThemeData buildTheme(BmColors c, ColorScheme scheme, Brightness brightness) {
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
    fontFamily: 'Roboto',
    extensions: <ThemeExtension<dynamic>>[c],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: c.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.field,
      hintStyle: TextStyle(color: c.textTertiary),
      labelStyle: TextStyle(color: c.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.brand, width: 1.2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.danger),
      ),
    ),
  );
}
