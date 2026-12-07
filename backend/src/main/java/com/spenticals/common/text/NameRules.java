package com.spenticals.common.text;

import com.spenticals.common.exception.BadRequestException;
import java.text.Normalizer;

/**
 * Shared rules for person names (register and profile update). A name is NFC-normalised, stripped of whitespace and
 * invisible characters at both ends, must contain at least one letter, digit, mark, symbol or punctuation code point
 * (so NBSP, em space, ideographic space, zero-width space, BOM, ... alone are rejected) and is limited to
 * {@value #MAX_LENGTH} code points measured AFTER normalisation. Not restricted to ASCII: Devanagari, Tamil, CJK and
 * emoji-only names are accepted (emoji are symbols).
 */
public final class NameRules {

    public static final int MAX_LENGTH = 100;
    public static final String BLANK_MESSAGE = "fullName must not be blank";
    public static final String INVALID_MESSAGE = "fullName contains invalid characters";
    public static final String SIZE_MESSAGE = "fullName size must be between 0 and " + MAX_LENGTH;

    private NameRules() {
    }

    /** Returns the normalised name to persist, or throws {@link BadRequestException} (400) with the usual message. */
    public static String normalizeName(String raw) {
        return normalize(raw, "fullName");
    }

    /** Same rules for any other name field (for example a group name); {@code field} is used in the 400 messages. */
    public static String normalize(String raw, String field) {
        if (raw == null) {
            throw new BadRequestException(field + " must not be blank");
        }
        String name = stripEdges(Normalizer.normalize(raw, Normalizer.Form.NFC));
        if (name.codePoints().noneMatch(NameRules::isVisible)) {
            throw new BadRequestException(field + " must not be blank");
        }
        if (name.codePoints().anyMatch(Character::isISOControl)) { // interior NUL/newline: PostgreSQL rejects NUL
            throw new BadRequestException(field + " contains invalid characters");
        }
        if (name.codePointCount(0, name.length()) > MAX_LENGTH) {
            throw new BadRequestException(field + " size must be between 0 and " + MAX_LENGTH);
        }
        return name;
    }

    /** Letter, digit, mark, symbol or punctuation. */
    static boolean isVisible(int cp) {
        return switch (Character.getType(cp)) {
            case Character.UPPERCASE_LETTER, Character.LOWERCASE_LETTER, Character.TITLECASE_LETTER,
                    Character.MODIFIER_LETTER, Character.OTHER_LETTER,
                    Character.DECIMAL_DIGIT_NUMBER, Character.LETTER_NUMBER, Character.OTHER_NUMBER,
                    Character.NON_SPACING_MARK, Character.COMBINING_SPACING_MARK, Character.ENCLOSING_MARK,
                    Character.MATH_SYMBOL, Character.CURRENCY_SYMBOL, Character.MODIFIER_SYMBOL,
                    Character.OTHER_SYMBOL,
                    Character.CONNECTOR_PUNCTUATION, Character.DASH_PUNCTUATION, Character.START_PUNCTUATION,
                    Character.END_PUNCTUATION, Character.INITIAL_QUOTE_PUNCTUATION,
                    Character.FINAL_QUOTE_PUNCTUATION, Character.OTHER_PUNCTUATION -> true;
            default -> false; // spaces, separators, control, format (U+200B, U+FEFF, ...), unassigned, private use
        };
    }

    private static String stripEdges(String s) {
        int start = 0;
        int end = s.length();
        while (start < end && !isVisible(s.codePointAt(start))) {
            start += Character.charCount(s.codePointAt(start));
        }
        while (end > start && !isVisible(s.codePointBefore(end))) {
            end -= Character.charCount(s.codePointBefore(end));
        }
        return s.substring(start, end);
    }
}
