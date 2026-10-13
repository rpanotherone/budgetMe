package com.budgetme.common.validation;

import jakarta.validation.ConstraintValidator;
import jakarta.validation.ConstraintValidatorContext;

public class NotBlankUnicodeValidator implements ConstraintValidator<NotBlankUnicode, String> {

    @Override
    public boolean isValid(String value, ConstraintValidatorContext context) {
        return value == null || hasVisibleCharacter(value);
    }

    static boolean hasVisibleCharacter(String value) {
        return value.codePoints().anyMatch(cp -> !isInvisible(cp));
    }

    private static boolean isInvisible(int cp) {
        if (Character.isWhitespace(cp) || Character.isSpaceChar(cp) || Character.isISOControl(cp)) {
            return true;
        }
        int type = Character.getType(cp);
        return type == Character.FORMAT // zero-width space/joiners, BOM, word joiner, bidi marks
                || type == Character.LINE_SEPARATOR
                || type == Character.PARAGRAPH_SEPARATOR
                || type == Character.SPACE_SEPARATOR
                || type == Character.UNASSIGNED
                || type == Character.PRIVATE_USE;
    }

    /** Trims Unicode whitespace and invisible edge characters; used before storing a validated name. */
    public static String clean(String value) {
        int start = 0;
        int end = value.length();
        while (start < end && isInvisible(value.codePointAt(start))) {
            start += Character.charCount(value.codePointAt(start));
        }
        while (end > start && isInvisible(value.codePointBefore(end))) {
            end -= Character.charCount(value.codePointBefore(end));
        }
        return value.substring(start, end);
    }
}
