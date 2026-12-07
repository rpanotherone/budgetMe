package com.spenticals.categories.validator;

import java.util.List;
import java.util.Set;

/**
 * THE list of icon keys a category may use (one place; the validator and the seed test use it). The keys are the
 * Material icon names offered by the Flutter icon manager (frontend/lib/features/icons/.../icon_manager_page.dart),
 * written without the "_rounded" suffix. The app maps a key to its IconData.
 */
public final class CategoryIcons {

    public static final List<String> KEYS = List.of(
            "restaurant", "delivery_dining", "shopping_cart", "directions_car", "monitor_heart", "home",
            "business", "flight", "tv", "menu_book", "paid", "card_giftcard",
            "local_cafe", "music_note", "bolt", "local_hospital", "local_gas_station", "sports_soccer");

    private static final Set<String> LOOKUP = Set.copyOf(KEYS);

    private CategoryIcons() {
    }

    public static boolean isAllowed(String key) {
        return key != null && LOOKUP.contains(key);
    }
}
