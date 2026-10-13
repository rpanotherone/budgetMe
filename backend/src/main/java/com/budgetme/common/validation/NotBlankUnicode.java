package com.budgetme.common.validation;

import jakarta.validation.Constraint;
import jakarta.validation.Payload;
import java.lang.annotation.Documented;
import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * A text must contain at least one visible character. Unlike {@code @NotBlank} (ASCII-ish {@code trim}), this also
 * rejects strings made only of Unicode whitespace (U+00A0, U+2003, ...), separators and invisible format characters
 * such as zero-width spaces (U+200B) or the BOM. {@code null} is valid (combine with {@code @NotNull} when required).
 */
@Documented
@Constraint(validatedBy = NotBlankUnicodeValidator.class)
@Target({ElementType.FIELD, ElementType.PARAMETER, ElementType.RECORD_COMPONENT})
@Retention(RetentionPolicy.RUNTIME)
public @interface NotBlankUnicode {

    String message() default "must not be blank";

    Class<?>[] groups() default {};

    Class<? extends Payload>[] payload() default {};
}
