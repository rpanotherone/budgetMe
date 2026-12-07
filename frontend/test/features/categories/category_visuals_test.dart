import 'package:spenticals/core/theme/app_theme.dart';
import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:spenticals/core/theme/category_colors.dart';
import 'package:spenticals/features/icons/data/category_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// `CategoryIcons.KEYS` on the backend, copied here on purpose: if the backend list changes this test must be
/// updated together with the key map.
const _backendKeys = <String>[
  'restaurant', 'delivery_dining', 'shopping_cart', 'directions_car',
  'monitor_heart', 'home', 'business', 'flight', 'tv', 'menu_book', 'paid',
  'card_giftcard', 'local_cafe', 'music_note', 'bolt', 'local_hospital',
  'local_gas_station', 'sports_soccer', //
];

/// `CategoryColors.PALETTE` on the backend.
const _backendPalette = <String>[
  '#6C2EFA', '#10B981', '#F59E0B', '#EF4444', '#3B82F6', '#EC4899',
  '#8B5CF6', '#06B6D4', '#64748B', //
];

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

void main() {
  group('icon keys', () {
    test('the app offers exactly the 18 keys the backend accepts', () {
      expect(categoryIconOptions.map((o) => o.key).toList(), _backendKeys);
    });

    test('every key maps to a distinct glyph and has a spoken label', () {
      final glyphs = <IconData>{};
      for (final o in categoryIconOptions) {
        expect(o.label.trim(), isNotEmpty, reason: o.key);
        expect(categoryIcon(o.key), o.icon, reason: o.key);
        expect(glyphs.add(o.icon), isTrue, reason: 'duplicate glyph ${o.key}');
      }
    });

    test('unknown, blank, differently cased or null keys fall back, never throw',
        () {
      for (final k in <String?>[null, '', ' ', 'shopping_bag', 'Restaurant',
          'restaurant ', 'work', '??']) {
        expect(categoryIcon(k), fallbackCategoryIcon, reason: '$k');
        expect(categoryIconOption(k), isNull);
      }
    });
  });

  group('colours', () {
    test('palette hex values equal the backend palette and the chart palette',
        () {
      expect(BmColors.categoryHexPalette, _backendPalette);
      for (final theme in <BmColors>[BmColors.dark, BmColors.light]) {
        // index 0 of the chart palette is the theme dependent chartBlue; the rest is shared.
        final chart = theme.chartPalette.skip(1).map(_hex).toList();
        expect(chart, BmColors.categoryHexPalette);
      }
    });

    test('every swatch is a strict upper-case #RRGGBB with a name', () {
      expect(categoryColorOptions, hasLength(_backendPalette.length));
      for (final o in categoryColorOptions) {
        expect(RegExp(r'^#[0-9A-F]{6}$').hasMatch(o.hex), isTrue, reason: o.hex);
        expect(o.name, isNotEmpty);
        expect(colorFromHex(o.hex), isNotNull);
      }
      expect(categoryColorOptions.map((o) => o.name).toSet(), hasLength(9));
    });

    test('hex parsing accepts strict values and never throws', () {
      expect(colorFromHex('#10B981'), const Color(0xFF10B981));
      expect(colorFromHex('#10b981'), const Color(0xFF10B981));
      expect(canonicalHex('#10b981'), '#10B981');
      for (final bad in <String?>[null, '', '10B981', '#10B98', '#10B9811',
          '#GGGGGG', 'red', '#10B981 ']) {
        expect(colorFromHex(bad), isNull, reason: '$bad');
        expect(canonicalHex(bad), isNull);
        expect(isStrictHexColor(bad), isFalse);
      }
    });

    test('colour names', () {
      expect(categoryColorName('#ef4444'), 'Red');
      expect(categoryColorName('#123456'), 'Custom colour');
      expect(categoryColorName(null), 'Custom colour');
    });

    test('themes still build (smoke)', () {
      expect(buildDarkTheme(), isNotNull);
      expect(buildLightTheme(), isNotNull);
    });
  });
}
