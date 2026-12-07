package com.spenticals.groups.validator;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import java.util.HashMap;
import java.util.Map;
import org.junit.jupiter.api.Test;

class GroupValidatorTest {

    private final GroupValidator validator = new GroupValidator();

    @Test
    void nameIsTrimmedNfcNormalisedAndLimitedToOneHundredCharacters() {
        assertThat(validator.normalizeName("  Home  ")).isEqualTo("Home");
        assertThat(validator.normalizeName("é")).isEqualTo("é"); // NFC
        assertThat(validator.normalizeName("a".repeat(100))).hasSize(100);
        assertThat(validator.normalizeName("परिवार")).isEqualTo("परिवार");
        assertThatThrownBy(() -> validator.normalizeName("a".repeat(101))).isInstanceOf(BadRequestException.class)
                .hasMessage("name size must be between 0 and 100");
        for (String bad : new String[] {null, "", "   ", "​﻿", "x\u0000y", "a\nb", "a\tb"}) {
            assertThatThrownBy(() -> validator.normalizeName(bad)).as("bad name").isInstanceOf(BadRequestException.class)
                    .hasMessageStartingWith("name ");
        }
    }

    @Test
    void roleParsingAcceptsTheThreeRolesAnyCaseAndRejectsEverythingElse() {
        assertThat(validator.parseRole("ADMIN")).isEqualTo(MemberRole.ADMIN);
        assertThat(validator.parseRole(" editor ")).isEqualTo(MemberRole.EDITOR);
        assertThat(validator.parseRole("Viewer")).isEqualTo(MemberRole.VIEWER);
        for (String bad : new String[] {null, "", "OWNER", "ROOT", "ADMINISTRATOR", "VIEWER;DROP", "1"}) {
            assertThatThrownBy(() -> validator.parseRole(bad)).isInstanceOf(BadRequestException.class)
                    .hasMessage("role must be one of ADMIN, EDITOR, VIEWER");
        }
    }

    @Test
    void inviteCodeIsTrimmedUpperCasedAndAnyWrongShapeIsAnIndistinguishable404() {
        assertThat(validator.normalizeInviteCode("  abcdefghjkmn ")).isEqualTo("ABCDEFGHJKMN");
        assertThat(validator.normalizeInviteCode("ABCDEFGH")).isEqualTo("ABCDEFGH"); // 8 is the lower bound
        assertThat(validator.normalizeInviteCode("A".repeat(20))).hasSize(20);
        for (String bad : new String[] {null, "", "SHORT", "A".repeat(21), "ABC DEF GHJK", "ABCDEFGH-JKM", "ABCDEFGHéJKM"}) {
            assertThatThrownBy(() -> validator.normalizeInviteCode(bad)).isInstanceOf(ResourceNotFoundException.class)
                    .hasMessage(GroupValidator.INVITE_INVALID_MESSAGE);
        }
    }

    @Test
    void settingsAreBoundedJson() {
        Map<String, Object> small = Map.of("currency", "INR", "nested", Map.of("a", 1));
        assertThat(validator.validateSettings(small)).isSameAs(small);
        Map<String, Object> big = new HashMap<>();
        big.put("blob", "x".repeat(GroupValidator.MAX_SETTINGS_JSON_CHARS));
        assertThatThrownBy(() -> validator.validateSettings(big)).isInstanceOf(BadRequestException.class)
                .hasMessageContaining("at most");
    }
}
