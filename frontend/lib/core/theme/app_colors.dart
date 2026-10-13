import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const Color brand = Color(0xFF6C2EFA);
  static const Color brandDeep = Color(0xFF4F46E5);
  static const Color lavender = Color(0xFFA78BFA);
  static const Color amber = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color success = Color(0xFF10B981);


  static const Color midnight = Color(0xFF0F0A1E);
  static const Color surface = Color(0xFF1A1030);
  static const Color surfaceHigh = Color(0xFF251840);

  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xB3FFFFFF);
  static const Color textTertiary = Color(0x99FFFFFF);

  static const Color border = Color(0x1FFFFFFF);
  static const Color field = Color(0x1AFFFFFF);
  static const Color card = Color(0x14FFFFFF);
  static const Color cardHigh = Color(0x21FFFFFF);

  /// WCAG relative-luminance contrast ratio of [fg] (composited over [bg] if translucent) against opaque [bg].
  static double contrastRatio(Color fg, Color bg) {
    final double l1 = Color.alphaBlend(fg, bg).computeLuminance();
    final double l2 = bg.computeLuminance();
    final double hi = l1 > l2 ? l1 : l2;
    final double lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// The lightest-needed variant of an accent colour that is readable as NORMAL-SIZE TEXT (>= 4.5:1, WCAG AA) on
  /// the worst-case card background. Plain accents such as [danger] are only ~3.3:1 to 3.9:1 on cards, so use
  /// this for text and keep the raw colour for icons, fills and borders.
  static Color legible(Color c) {
    final Color bg = Color.alphaBlend(cardHigh, surface);
    for (int step = 0; step <= 10; step++) {
      final Color candidate = Color.lerp(c, Colors.white, step / 10)!;
      if (contrastRatio(candidate, bg) >= 4.5) {
        return candidate;
      }
    }
    return Colors.white;
  }
}
