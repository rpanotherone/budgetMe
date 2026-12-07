import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// WCAG AA role-pair checks for BOTH themes (recomputed from BmColors, translucent roles composited over the
/// surface they sit on). Dark values include the approved a11y v1.1 fixes (D-1..D-5, D-7, D-8).
void main() {
  final themes = <String, BmColors>{
    'dark': BmColors.dark,
    'light': BmColors.light
  };

  for (final t in themes.entries) {
    final c = t.value;
    // Opaque backgrounds text actually sits on.
    final backgrounds = <String, Color>{
      'background': c.background,
      'surface': c.surface,
      'surfaceHigh': c.surfaceHigh,
      'card': Color.alphaBlend(c.card, c.surface),
      'cardHigh': Color.alphaBlend(c.cardHigh, c.surface),
      'field': Color.alphaBlend(c.field, c.surface),
    };
    final texts = <String, Color>{
      'textPrimary': c.textPrimary,
      'textSecondary': c.textSecondary,
      'textTertiary': c.textTertiary,
      'accentText': c.accentText,
      'amberText': c.amberText,
      'successText': c.successText,
      'dangerText': c.dangerText,
    };
    for (final tx in texts.entries) {
      for (final bg in backgrounds.entries) {
        test('${t.key}: ${tx.key} on ${bg.key} >= 4.5:1', () {
          final r = BmColors.contrastRatio(tx.value, bg.value);
          expect(r, greaterThanOrEqualTo(4.5),
              reason: '${tx.key} on ${bg.key} = ${r.toStringAsFixed(2)}');
        });
      }
    }

    test('${t.key}: onBrand on brand and brandDeep >= 4.5:1', () {
      expect(BmColors.contrastRatio(c.onBrand, c.brand),
          greaterThanOrEqualTo(4.5));
      expect(BmColors.contrastRatio(c.onBrand, c.brandDeep),
          greaterThanOrEqualTo(4.5));
    });

    test('${t.key}: warning banner text on its container >= 4.5:1', () {
      expect(BmColors.contrastRatio(c.onWarningContainer, c.warningContainer),
          greaterThanOrEqualTo(4.5));
    });

    test('${t.key}: legible() output always reads as text on cards', () {
      final bg = Color.alphaBlend(c.cardHigh, c.surface);
      for (final accent in <Color>[
        c.danger,
        c.success,
        c.amber,
        c.accent,
        c.brand,
        c.chartBlue
      ]) {
        expect(BmColors.contrastRatio(c.legible(accent), bg),
            greaterThanOrEqualTo(4.5));
      }
    });
  }

  for (final t in themes.entries) {
    final c = t.value;
    group('${t.key}: non-text boundaries (3:1)', () {
      test('borderStrong on surface, card and field', () {
        expect(BmColors.contrastRatio(c.borderStrong, c.surface),
            greaterThanOrEqualTo(3));
        expect(
            BmColors.contrastRatio(
                c.borderStrong, Color.alphaBlend(c.field, c.surface)),
            greaterThanOrEqualTo(3));
        expect(
            BmColors.contrastRatio(
                c.borderStrong, Color.alphaBlend(c.card, c.surface)),
            greaterThanOrEqualTo(3));
      });
      test('focusRing on background and surface', () {
        expect(BmColors.contrastRatio(c.focusRing, c.background),
            greaterThanOrEqualTo(3));
        expect(BmColors.contrastRatio(c.focusRing, c.surface),
            greaterThanOrEqualTo(3));
      });
      test('switch thumb (background) on the success track >= 3:1', () {
        expect(BmColors.contrastRatio(c.background, c.success),
            greaterThanOrEqualTo(3));
      });
    });
  }

  test('dark values equal the pre-refactor palette (no brand hex changed)', () {
    const d = BmColors.dark;
    expect(d.brand, const Color(0xFF6C2EFA));
    expect(d.background, const Color(0xFF0F0A1E));
    expect(d.amber, const Color(0xFFF59E0B));
    expect(d.accent, const Color(0xFFA78BFA));
    expect(d.surface, const Color(0xFF1A1030));
    expect(d.surfaceHigh, const Color(0xFF251840));
    expect(BmColors.light.brand, d.brand);
    expect(BmColors.light.accent, d.accent);
  });

  test('lerp endpoints and copyWith', () {
    final a = BmColors.dark.lerp(BmColors.light, 0);
    final b = BmColors.dark.lerp(BmColors.light, 1);
    expect(a.surface, BmColors.dark.surface);
    expect(b.surface, BmColors.light.surface);
    expect(BmColors.dark.copyWith(brand: Colors.red).brand, Colors.red);
    expect(BmColors.dark.copyWith().surface, BmColors.dark.surface);
  });
}
