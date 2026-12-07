package com.spenticals.categories.validator;

import java.util.List;
import java.util.Locale;
import java.util.regex.Pattern;

/**
 * Colours are stored as {@code #RRGGBB} (the column is varchar(7), so palette keys cannot be stored). {@link #PALETTE}
 * is the approved chart palette of the Flutter app (theme independent members of {@code BmColors.chartPalette}); the
 * system defaults use only these. Users may also send any other strict {@code #RRGGBB} value (custom colour).
 */
public final class CategoryColors {

    public static final List<String> PALETTE = List.of(
            "#6C2EFA", "#10B981", "#F59E0B", "#EF4444", "#3B82F6", "#EC4899", "#8B5CF6", "#06B6D4", "#64748B");

    private static final Pattern HEX = Pattern.compile("#[0-9A-Fa-f]{6}");

    private CategoryColors() {
    }

    public static boolean isValid(String color) {
        return color != null && HEX.matcher(color).matches();
    }

    /** Upper-case canonical form of a valid colour. */
    public static String canonical(String color) {
        return color.toUpperCase(Locale.ROOT);
    }
}
