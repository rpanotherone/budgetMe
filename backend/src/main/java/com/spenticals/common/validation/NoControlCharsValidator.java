package com.spenticals.common.validation;

import jakarta.validation.ConstraintValidator;
import jakarta.validation.ConstraintValidatorContext;

public class NoControlCharsValidator implements ConstraintValidator<NoControlChars, String> {

    @Override
    public boolean isValid(String value, ConstraintValidatorContext context) {
        return value == null || !containsControl(value);
    }

    public static boolean containsControl(String value) {
        return value.codePoints().anyMatch(Character::isISOControl);
    }
}
