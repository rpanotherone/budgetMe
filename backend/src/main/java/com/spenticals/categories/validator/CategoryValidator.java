package com.spenticals.categories.validator;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.text.NameRules;
import java.util.Locale;
import org.springframework.stereotype.Component;

/** Input rules of the categories module that are not plain bean-validation annotations. */
@Component
public class CategoryValidator {

    public static final String ICON_MESSAGE = "icon must be one of: " + String.join(", ", CategoryIcons.KEYS);
    public static final String COLOR_MESSAGE = "color must be a #RRGGBB hex value";
    public static final String TYPE_MESSAGE = "type must be EXPENSE or INCOME";

    /** Trim, NFC, 1-100 characters, no control characters (shared NameRules). */
    public String normalizeName(String raw) {
        return NameRules.normalize(raw, "name");
    }

    public String normalizeDisplayName(String raw) {
        return NameRules.normalize(raw, "displayName");
    }

    /** The icon key exactly as offered by the icon manager (case-sensitive, no trimming), else 400. */
    public String validateIcon(String raw) {
        if (!CategoryIcons.isAllowed(raw)) {
            throw new BadRequestException(ICON_MESSAGE);
        }
        return raw;
    }

    /** Strict {@code #RRGGBB}; returned upper-case. Anything else (names, 3-digit hex, spaces, alpha) is 400. */
    public String validateColor(String raw) {
        if (!CategoryColors.isValid(raw)) {
            throw new BadRequestException(COLOR_MESSAGE);
        }
        return CategoryColors.canonical(raw);
    }

    /** Query parameter {@code type}: null means "both"; otherwise EXPENSE or INCOME (any case), else 400. */
    public TransactionType parseTypeFilter(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        try {
            return TransactionType.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException unknown) {
            throw new BadRequestException(TYPE_MESSAGE);
        }
    }

    /** True for the "clear" value of an optional text field: empty or blank text. */
    public static boolean isClear(String raw) {
        return raw != null && raw.isBlank();
    }
}
