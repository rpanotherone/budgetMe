import 'package:budgetme/core/theme/app_radius.dart';
import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';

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

/// The light theme (approved UX-THEME-1 palette in [BmColors.light]) with an explicit [ColorScheme].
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
    switchTheme: SwitchThemeData(
      // D-8: the thumb is the page background role (7.0:1 on the success track in dark, 3.4:1 in light).
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? c.background
            : c.textTertiary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? c.success : c.field,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? Colors.transparent
            : c.borderStrong,
      ),
    ),
    radioTheme: RadioThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? c.accentText
            : c.borderStrong,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.field,
      hintStyle: TextStyle(color: c.textTertiary),
      labelStyle: TextStyle(color: c.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.focusRing, width: 2),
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
