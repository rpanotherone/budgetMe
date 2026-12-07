package com.spenticals.common.text;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.exception.BadRequestException;
import org.junit.jupiter.api.Test;

class NameRulesTest {

    @Test
    void rejectsNamesWithoutAnyVisibleCharacter() {
        for (String s : new String[] {"", " ", "\t\n", " ", " ", "　", "​", "‍", "﻿",
                "⁠", " ", " ​   ", "\u0000"}) {
            assertThatThrownBy(() -> NameRules.normalizeName(s)).as("U+" + Integer.toHexString(s.isEmpty() ? 0 : s.charAt(0)))
                    .isInstanceOf(BadRequestException.class).hasMessage("fullName must not be blank");
        }
        assertThatThrownBy(() -> NameRules.normalizeName(null)).isInstanceOf(BadRequestException.class);
    }

    @Test
    void acceptsRealNamesInAnyScriptAndTrimsEdges() {
        assertThat(NameRules.normalizeName("Rahul")).isEqualTo("Rahul");
        assertThat(NameRules.normalizeName("राहुल शर्मा"))
                .isEqualTo("राहुल शर्मा");
        assertThat(NameRules.normalizeName("O'Brien-Smith")).isEqualTo("O'Brien-Smith");
        assertThat(NameRules.normalizeName("  Ann  ")).isEqualTo("Ann");
        assertThat(NameRules.normalizeName(" Ann ​")).isEqualTo("Ann");
        assertThat(NameRules.normalizeName("😀")).isEqualTo("😀"); // emoji-only = symbol: allowed
        assertThat(NameRules.normalizeName("张伟")).isEqualTo("张伟");
    }

    @Test
    void normalisesToNfc() {
        assertThat(NameRules.normalizeName("Café")).isEqualTo("Café");
    }

    @Test
    void lengthIsCountedInCodePointsAfterNormalisation() {
        assertThat(NameRules.normalizeName("a".repeat(100))).hasSize(100);
        assertThatThrownBy(() -> NameRules.normalizeName("a".repeat(101)))
                .isInstanceOf(BadRequestException.class).hasMessage("fullName size must be between 0 and 100");
        // 100 emoji = 200 UTF-16 units but 100 code points: allowed; padding spaces do not count
        assertThat(NameRules.normalizeName("😀".repeat(100) + " ".repeat(20))).hasSize(200);
        // 100 'e' + combining acute composes to precomposed chars: 100 code points after NFC
        assertThat(NameRules.normalizeName("é".repeat(100)).codePointCount(0, 100)).isEqualTo(100);
    }
}
