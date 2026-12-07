package com.spenticals.common.text;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.exception.BadRequestException;
import org.junit.jupiter.api.Test;

/** {@code NameRules.normalize(raw, field)} (used for group names) follows the same rules as the full name. */
class NameRulesFieldLabelTest {

    @Test
    void sameRulesWithTheFieldNameInTheMessages() {
        assertThat(NameRules.normalize("  Home  ", "name")).isEqualTo("Home");
        assertThatThrownBy(() -> NameRules.normalize("  ", "name")).isInstanceOf(BadRequestException.class)
                .hasMessage("name must not be blank");
        assertThatThrownBy(() -> NameRules.normalize(null, "name")).hasMessage("name must not be blank");
        assertThatThrownBy(() -> NameRules.normalize("a\u0000b", "name")).hasMessage("name contains invalid characters");
        assertThatThrownBy(() -> NameRules.normalize("a".repeat(101), "name")).hasMessage("name size must be between 0 and 100");
    }

    @Test
    void fullNameMessagesAreUnchanged() {
        assertThatThrownBy(() -> NameRules.normalizeName(" ")).hasMessage(NameRules.BLANK_MESSAGE);
        assertThatThrownBy(() -> NameRules.normalizeName("a\u0000b")).hasMessage(NameRules.INVALID_MESSAGE);
        assertThatThrownBy(() -> NameRules.normalizeName("a".repeat(101))).hasMessage(NameRules.SIZE_MESSAGE);
    }
}
