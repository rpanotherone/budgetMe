import 'package:budgetme/core/theme/bm_colors.dart';
import 'package:budgetme/core/validation/validators.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final entry in <String, BmColors>{
    'light': BmColors.light,
    'dark': BmColors.dark
  }.entries) {
    final c = entry.value;
    group('glyph tone (${entry.key})', () {
      for (final t in BmTone.values) {
        if (entry.key == 'light') {
          test('${t.name} glyph on its 18% tint is >= 3:1 (non-text graphic)', () {
            final tint = Color.alphaBlend(c.tone(t).withValues(alpha: 0.18), c.card);
            expect(BmColors.contrastRatio(c.glyph(t), tint), greaterThanOrEqualTo(3.0));
          });
        }
        test('${t.name} glyphOn(raw role) == glyph(tone)', () {
          expect(c.glyphOn(c.tone(t)), c.glyph(t));
        });
      }
    });
  }
  test('dark glyphs are the unchanged graphic roles', () {
    for (final t in BmTone.values) {
      expect(BmColors.dark.glyph(t), BmColors.dark.tone(t));
    }
  });
  test('formatPhoneDisplay groups Indian numbers, leaves others', () {
    expect(formatPhoneDisplay('+919876543210'), '+91 98765 43210');
    expect(formatPhoneDisplay('+14155550123'), '+14155550123');
    expect(formatPhoneDisplay(null), '');
    expect(normalizePhone('+91 98765 43210'), '+919876543210');
  });
}
