import 'package:spenticals/core/theme/bm_colors.dart';
import 'package:flutter/painting.dart';

final RegExp _hex = RegExp(r'^#[0-9A-Fa-f]{6}$');

/// True for a strict `#RRGGBB` value, the only colour format the Categories API accepts.
bool isStrictHexColor(String? value) => value != null && _hex.hasMatch(value);

/// Upper-case canonical form (the API stores colours upper-case), or null when [value] is not a strict hex.
String? canonicalHex(String? value) =>
    isStrictHexColor(value) ? value!.toUpperCase() : null;

/// `#RRGGBB` to an opaque [Color]; null for null, blank or malformed values (never throws).
Color? colorFromHex(String? value) {
  if (!isStrictHexColor(value)) return null;
  return Color(0xFF000000 | int.parse(value!.substring(1), radix: 16));
}

/// One colour a category can use: the stored [hex] and a spoken [name].
class CategoryColorOption {
  const CategoryColorOption(this.hex, this.name);

  final String hex;
  final String name;
}

const List<String> _names = <String>[
  'Violet',
  'Green',
  'Amber',
  'Red',
  'Blue',
  'Pink',
  'Lavender',
  'Cyan',
  'Slate',
];

/// The swatches offered when choosing a category colour (hex values come from [BmColors.categoryHexPalette]).
final List<CategoryColorOption> categoryColorOptions = <CategoryColorOption>[
  for (var i = 0; i < BmColors.categoryHexPalette.length; i++)
    CategoryColorOption(BmColors.categoryHexPalette[i], _names[i]),
];

/// Spoken name of a stored colour: the palette name, or "Custom colour".
String categoryColorName(String? hex) {
  final c = canonicalHex(hex);
  for (final o in categoryColorOptions) {
    if (o.hex == c) return o.name;
  }
  return 'Custom colour';
}
