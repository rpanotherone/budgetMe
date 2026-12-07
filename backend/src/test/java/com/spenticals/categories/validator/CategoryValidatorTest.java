package com.spenticals.categories.validator;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import org.junit.jupiter.api.Test;

class CategoryValidatorTest {

    private final CategoryValidator validator = new CategoryValidator();

    @Test
    void nameIsTrimmedNfcNormalisedAndLimitedToOneHundredCharacters() {
        assertThat(validator.normalizeName("  Dining out  ")).isEqualTo("Dining out");
        assertThat(validator.normalizeName("é")).isEqualTo("é"); // NFC
        assertThat(validator.normalizeName("a".repeat(100))).hasSize(100);
        assertThat(validator.normalizeName("किराना")).isEqualTo("किराना");
        assertThatThrownBy(() -> validator.normalizeName("a".repeat(101))).isInstanceOf(BadRequestException.class)
                .hasMessage("name size must be between 0 and 100");
        for (String bad : new String[] {null, "", "   ", "​﻿", "x\u0000y", "a\nb", "a\tb"}) {
            assertThatThrownBy(() -> validator.normalizeName(bad)).as("%s", bad).isInstanceOf(BadRequestException.class);
        }
    }

    @Test
    void displayNameUsesTheSameRulesWithItsOwnFieldLabel() {
        assertThat(validator.normalizeDisplayName(" Food ")).isEqualTo("Food");
        assertThatThrownBy(() -> validator.normalizeDisplayName("a".repeat(101)))
                .hasMessage("displayName size must be between 0 and 100");
        assertThatThrownBy(() -> validator.normalizeDisplayName("a\u0000b")).hasMessage("displayName contains invalid characters");
    }

    @Test
    void everyAllowedIconKeyPassesAndEverythingElseIsRejectedStrictly() {
        assertThat(CategoryIcons.KEYS).hasSize(18).doesNotHaveDuplicates();
        for (String key : CategoryIcons.KEYS) {
            assertThat(validator.validateIcon(key)).isEqualTo(key);
        }
        for (String bad : new String[] {null, "", " ", "home ", " home", "Home", "HOME", "home_rounded", "rocket",
                "../home", "home\u0000"}) {
            assertThatThrownBy(() -> validator.validateIcon(bad)).as("%s", bad)
                    .isInstanceOf(BadRequestException.class).hasMessage(CategoryValidator.ICON_MESSAGE);
        }
    }

    @Test
    void colourMustBeAStrictSixDigitHashHexAndIsUpperCased() {
        assertThat(validator.validateColor("#6c2efa")).isEqualTo("#6C2EFA");
        assertThat(validator.validateColor("#6C2EFA")).isEqualTo("#6C2EFA");
        for (String hex : CategoryColors.PALETTE) {
            assertThat(validator.validateColor(hex)).isEqualTo(hex);
        }
        for (String bad : new String[] {null, "", "red", "6C2EFA", "#6C2EF", "#6C2EFAA", "#GGGGGG", "#fff", " #6C2EFA",
                "#6C2EFA ", "#6C2EFA\n", "rgb(1,2,3)", "#6C2E-A", "#６C2EFA"}) {
            assertThatThrownBy(() -> validator.validateColor(bad)).as("%s", bad)
                    .isInstanceOf(BadRequestException.class).hasMessage(CategoryValidator.COLOR_MESSAGE);
        }
    }

    @Test
    void typeFilterIsOptionalCaseInsensitiveAndStrict() {
        assertThat(validator.parseTypeFilter(null)).isNull();
        assertThat(validator.parseTypeFilter("")).isNull();
        assertThat(validator.parseTypeFilter(" expense ")).isEqualTo(TransactionType.EXPENSE);
        assertThat(validator.parseTypeFilter("INCOME")).isEqualTo(TransactionType.INCOME);
        assertThatThrownBy(() -> validator.parseTypeFilter("SAVINGS")).isInstanceOf(BadRequestException.class)
                .hasMessage(CategoryValidator.TYPE_MESSAGE);
    }

    @Test
    void blankTextMeansClear() {
        assertThat(CategoryValidator.isClear("")).isTrue();
        assertThat(CategoryValidator.isClear("  ")).isTrue();
        assertThat(CategoryValidator.isClear(null)).isFalse();
        assertThat(CategoryValidator.isClear("x")).isFalse();
    }
}
