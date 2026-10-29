import 'package:flutter/material.dart';

/// The owner's FIXED brand constants (changing a hex needs the owner's approval). Widgets must not use these
/// directly: read colours through `context.bm` (see `bm_colors.dart`); a guard test enforces it.
class AppColors {
  const AppColors._();

  static const Color brand = Color(0xFF6C2EFA);
  static const Color brandDeep = Color(0xFF4F46E5);
  static const Color lavender = Color(0xFFA78BFA);
  static const Color amber = Color(0xFFF59E0B);
  static const Color midnight = Color(0xFF0F0A1E);
}
