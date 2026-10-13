package com.budgetme.common.validation;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;

class NotBlankUnicodeValidatorTest {

    private final NotBlankUnicodeValidator v = new NotBlankUnicodeValidator();

    @Test
    void rejectsEmptyAndAnyMixOfInvisibleCharacters() {
        for (String s : new String[] {"", " ", "\t\n", " ", " ", "​", "﻿", "⁠",
                " ", "　", " ​   "}) {
            assertThat(v.isValid(s, null)).as("blank: U+" + (s.isEmpty() ? "none" : Integer.toHexString(s.charAt(0))))
                    .isFalse();
        }
    }

    @Test
    void acceptsNullAndRealNamesIncludingNonLatinAndEmoji() {
        assertThat(v.isValid(null, null)).isTrue();
        for (String s : new String[] {"Ada", " Ada ", " Ada​", "Émile Zola", "张伟", "अनिता", "😀"}) {
            assertThat(v.isValid(s, null)).as(s).isTrue();
        }
    }

    @Test
    void cleanStripsUnicodeWhitespaceAndInvisibleEdgesButKeepsInnerText() {
        assertThat(NotBlankUnicodeValidator.clean("  Ada Lovelace​ ")).isEqualTo("Ada Lovelace");
        assertThat(NotBlankUnicodeValidator.clean("Ada")).isEqualTo("Ada");
    }
}
