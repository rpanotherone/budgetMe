import 'dart:math' as math;

import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG 2.x relative luminance of an opaque colour.
double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// Composite [fg] (may be translucent) over an opaque [bg].
Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

double contrast(Color fg, Color bg) {
  final f = _over(fg, bg);
  final l1 = _luminance(f);
  final l2 = _luminance(bg);
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // Opaque backgrounds text actually sits on. Cards are translucent white over the page surface.
  final backgrounds = <String, Color>{
    'surface': AppColors.surface,
    'surfaceHigh': AppColors.surfaceHigh,
    'midnight': AppColors.midnight,
    'card': _over(AppColors.card, AppColors.surface),
    'cardHigh': _over(AppColors.cardHigh, AppColors.surface),
    'field': _over(AppColors.field, AppColors.surface),
  };

  // Normal-size text colours used in the app (WCAG AA: 4.5:1).
  final texts = <String, Color>{
    'textPrimary': AppColors.textPrimary,
    'textSecondary': AppColors.textSecondary,
    'textTertiary': AppColors.textTertiary,
    'lavender': AppColors.lavender,
    'legible(danger)': AppColors.legible(AppColors.danger),
    'legible(success)': AppColors.legible(AppColors.success),
    'legible(amber)': AppColors.legible(AppColors.amber),
    'legible(brand)': AppColors.legible(AppColors.brand),
  };

  for (final t in texts.entries) {
    for (final b in backgrounds.entries) {
      test('${t.key} on ${b.key} meets WCAG AA (4.5:1)', () {
        final ratio = contrast(t.value, b.value);
        expect(ratio, greaterThanOrEqualTo(4.5),
            reason: '${t.key} on ${b.key} = ${ratio.toStringAsFixed(2)}');
      });
    }
  }

  test('white label on the brand button meets AA', () {
    final ratio = contrast(Colors.white, AppColors.brand);
    expect(ratio, greaterThanOrEqualTo(4.5),
        reason: 'white on brand = ${ratio.toStringAsFixed(2)}');
  });
}
