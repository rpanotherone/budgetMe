import 'package:flutter/material.dart';

/// One icon a category can use: the [key] the Categories API stores (a `CategoryIcons.KEYS` entry on the backend,
/// case-sensitive), a spoken [label] and the Material glyph.
class CategoryIconOption {
  const CategoryIconOption(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;
}

/// Exactly the 18 keys the backend accepts, in the order of the icon manager grid. Adding a key here without adding
/// it to the backend validator would make saves fail with 400, so do not.
const List<CategoryIconOption> categoryIconOptions = <CategoryIconOption>[
  CategoryIconOption('restaurant', 'Restaurant', Icons.restaurant_rounded),
  CategoryIconOption(
      'delivery_dining', 'Delivery', Icons.delivery_dining_rounded),
  CategoryIconOption('shopping_cart', 'Shopping cart',
      Icons.shopping_cart_rounded),
  CategoryIconOption('directions_car', 'Car', Icons.directions_car_rounded),
  CategoryIconOption(
      'monitor_heart', 'Health monitor', Icons.monitor_heart_rounded),
  CategoryIconOption('home', 'Home', Icons.home_rounded),
  CategoryIconOption('business', 'Business', Icons.business_rounded),
  CategoryIconOption('flight', 'Flight', Icons.flight_rounded),
  CategoryIconOption('tv', 'TV', Icons.tv_rounded),
  CategoryIconOption('menu_book', 'Book', Icons.menu_book_rounded),
  CategoryIconOption('paid', 'Money', Icons.paid_rounded),
  CategoryIconOption('card_giftcard', 'Gift', Icons.card_giftcard_rounded),
  CategoryIconOption('local_cafe', 'Cafe', Icons.local_cafe_rounded),
  CategoryIconOption('music_note', 'Music', Icons.music_note_rounded),
  CategoryIconOption('bolt', 'Electricity', Icons.bolt_rounded),
  CategoryIconOption('local_hospital', 'Hospital', Icons.local_hospital_rounded),
  CategoryIconOption(
      'local_gas_station', 'Fuel', Icons.local_gas_station_rounded),
  CategoryIconOption('sports_soccer', 'Sports', Icons.sports_soccer_rounded),
];

/// Shown for a category without an icon or with a key this app does not know (a newer backend); never throws.
const IconData fallbackCategoryIcon = Icons.category_rounded;

final Map<String, CategoryIconOption> _byKey = <String, CategoryIconOption>{
  for (final o in categoryIconOptions) o.key: o,
};

/// The option for a stored key, or null when blank or unknown.
CategoryIconOption? categoryIconOption(String? key) => _byKey[key];

/// Key to glyph, with the neutral fallback.
IconData categoryIcon(String? key) =>
    categoryIconOption(key)?.icon ?? fallbackCategoryIcon;
