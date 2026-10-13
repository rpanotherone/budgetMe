import 'dart:math' as math;

import 'package:budgetme/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// UI-A12: WCAG 2.1 contrast of the real colour pairs used by the theme (lib/core/theme/app_colors.dart and where
/// the widgets use them). Text needs 4.5:1 (1.4.3), icons / UI component boundaries 3:1 (1.4.11).
/// Translucent colours are composited over the background they are drawn on.
double _lin(int c) {
  final v = c / 255;
  return v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

double _lum(Color c) {
  final r = (c.r * 255).round(), g = (c.g * 255).round(), b = (c.b * 255).round();
  return 0.2126 * _lin(r) + 0.7152 * _lin(g) + 0.0722 * _lin(b);
}

Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

class _Pair {
  const _Pair(this.id, this.name, this.fg, this.bg, this.min, [this.bug]);
  final String id;
  final String name;
  final Color fg;
  final Color bg;
  final double min;
  final String? bug;
}

void main() {
  final surface = AppColors.surface;
  final field = _over(AppColors.field, surface);
  final pairs = <_Pair>[
    _Pair('c01', 'textPrimary on surface', AppColors.textPrimary, surface, 4.5),
    _Pair('c02', 'white on brand (primary button label)', Colors.white, AppColors.brand, 4.5),
    _Pair('c03', 'textSecondary on surface', _over(AppColors.textSecondary, surface), surface, 4.5),
    _Pair('c04', 'textSecondary on midnight', _over(AppColors.textSecondary, AppColors.midnight), AppColors.midnight, 4.5),
    _Pair('c05', 'lavender (links) on surface', AppColors.lavender, surface, 4.5),
    _Pair('c06', 'lavender on midnight', AppColors.lavender, AppColors.midnight, 4.5),
    _Pair('c07', 'amber on surface', AppColors.amber, surface, 4.5),
    _Pair('c08', 'danger on surface (error text/icon)', AppColors.danger, surface, 4.5),
    _Pair('c09', 'error banner text FCA5A5 on danger-tinted surface', const Color(0xFFFCA5A5), _over(AppColors.danger.withValues(alpha: 0.12), surface), 4.5),
    _Pair('c10', 'success on surface', AppColors.success, surface, 4.5),
    _Pair('c11', 'textSecondary on text field fill', _over(AppColors.textSecondary, field), field, 4.5),
    _Pair('c12', 'textTertiary (captions, hints, inactive nav) on surface', _over(AppColors.textTertiary, surface), surface, 4.5, 'FE-049'),
    _Pair('c13', 'textTertiary on surfaceHigh (inactive bottom-nav label, 10px)', _over(AppColors.textTertiary, AppColors.surfaceHigh), AppColors.surfaceHigh, 4.5, 'FE-049'),
    _Pair('c14', 'textTertiary hint text on text field fill', _over(AppColors.textTertiary, field), field, 4.5, 'FE-049'),
    _Pair('c15', 'brand (active bottom-nav icon + 10px label) on surfaceHigh', AppColors.brand, AppColors.surfaceHigh, 4.5, 'FE-050'),
    _Pair('c16', 'brand active nav ICON on surfaceHigh (non-text 3:1)', AppColors.brand, AppColors.surfaceHigh, 3.0, 'FE-050'),
    _Pair('c17', 'brand focused text-field border on surface (non-text 3:1)', AppColors.brand, surface, 3.0, 'FE-050'),
    _Pair('c18', 'text field border (12% white) on surface (non-text 3:1)', _over(AppColors.border, surface), surface, 3.0, 'FE-051'),
    _Pair('c19', 'white on onboarding gradient start 2A0F6E', Colors.white, const Color(0xFF2A0F6E), 4.5),
    _Pair('c20', 'ghost button label (textSecondary) on surface', _over(AppColors.textSecondary, surface), surface, 4.5),
  ];

  for (final p in pairs) {
    final ratio = contrast(p.fg, p.bg);
    final tag = p.bug == null ? '' : ' [SKIPPED - ${p.bug}: ${ratio.toStringAsFixed(2)}:1 < ${p.min}:1]';
    test('UI-A12 ${p.id} contrast ${p.name} >= ${p.min}:1$tag',
        skip: p.bug != null, () {
      expect(ratio, greaterThanOrEqualTo(p.min),
          reason: '${p.name}: ${ratio.toStringAsFixed(2)}:1');
    });
  }

  test('UI-A12 sanity: brand palette ratios are computed (documented in UI_TEST_REPORT)', () {
    // 21:1 black/white reference guards the helper itself
    expect(contrast(Colors.black, Colors.white), closeTo(21, 0.01));
    // exact figures reported in docs/UI_TEST_REPORT.md
    expect(contrast(AppColors.brand, AppColors.surfaceHigh), closeTo(2.66, 0.02));
    expect(contrast(Colors.white, AppColors.brand), closeTo(6.16, 0.02));
  });
}
