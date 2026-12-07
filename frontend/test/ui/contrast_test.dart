import 'dart:math' as math;

import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// UI-A12: independent WCAG 2.1 contrast check of the real role pairs of BOTH themes (BmColors.dark / BmColors.light).
/// Text needs 4.5:1 (1.4.3); icons, focus ring and control boundaries 3:1 (1.4.11). Translucent roles are composited
/// over the surface they sit on. Computed here independently of test/core/theme/contrast_test.dart.
double _lin(int c) {
  final v = c / 255;
  return v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
}

double _lum(Color c) {
  final r = (c.r * 255).round(), g = (c.g * 255).round(), b = (c.b * 255).round();
  return 0.2126 * _lin(r) + 0.7152 * _lin(g) + 0.0722 * _lin(b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

void main() {
  for (final entry in <String, BmColors>{'dark': BmColors.dark, 'light': BmColors.light}.entries) {
    final t = entry.key;
    final c = entry.value;
    final card = _over(c.card, c.surface);
    final field = _over(c.field, c.surface);
    final pairs = <String, List<Object>>{
      'textPrimary on surface': [c.textPrimary, c.surface, 4.5],
      'textPrimary on background': [c.textPrimary, c.background, 4.5],
      'textPrimary on card': [c.textPrimary, card, 4.5],
      'textPrimary on surfaceHigh': [c.textPrimary, c.surfaceHigh, 4.5],
      'textSecondary on surface': [_over(c.textSecondary, c.surface), c.surface, 4.5],
      'textSecondary on card': [_over(c.textSecondary, card), card, 4.5],
      'textSecondary on field': [_over(c.textSecondary, field), field, 4.5],
      'textTertiary on surface': [_over(c.textTertiary, c.surface), c.surface, 4.5],
      'textTertiary on surfaceHigh (inactive nav label)': [_over(c.textTertiary, c.surfaceHigh), c.surfaceHigh, 4.5],
      'textTertiary on field (hint)': [_over(c.textTertiary, field), field, 4.5],
      'textTertiary on card': [_over(c.textTertiary, card), card, 4.5],
      'onBrand on brand (primary button)': [c.onBrand, c.brand, 4.5],
      'accentText on surface (links)': [c.accentText, c.surface, 4.5],
      'amberText on surface': [c.amberText, c.surface, 4.5],
      'successText on surface': [c.successText, c.surface, 4.5],
      'dangerText on surface (errors)': [c.dangerText, c.surface, 4.5],
      'onWarningContainer on warningContainer': [c.onWarningContainer, c.warningContainer, 4.5],
      'accentText on surfaceHigh (active nav icon + label)': [c.accentText, c.surfaceHigh, 4.5],
      'focusRing on surface (3:1)': [c.focusRing, c.surface, 3.0],
      'borderStrong on surface (input boundary, 3:1)': [c.borderStrong, c.surface, 3.0],
      'borderStrong on field (3:1)': [c.borderStrong, field, 3.0],
    };
    for (final p in pairs.entries) {
      final fg = p.value[0] as Color;
      final bg = p.value[1] as Color;
      final min = p.value[2] as double;
      test('UI-A12 [$t] ${p.key} >= $min:1', () {
        final r = contrast(fg, bg);
        expect(r, greaterThanOrEqualTo(min), reason: '$t ${p.key}: ${r.toStringAsFixed(2)}:1');
      });
    }
  }

  test('UI-A12 helper sanity: black/white = 21:1', () {
    expect(contrast(Colors.black, Colors.white), closeTo(21, 0.01));
  });
}
