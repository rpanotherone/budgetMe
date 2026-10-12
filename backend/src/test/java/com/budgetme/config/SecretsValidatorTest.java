package com.budgetme.config;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import org.junit.jupiter.api.Test;

class SecretsValidatorTest {

    @Test
    void localAllowsDevSecret() {
        assertThatCode(() -> SecretsValidator.validate(SecretsValidator.DEV_SECRET, true)).doesNotThrowAnyException();
    }

    @Test
    void nonLocalRejectsMissingDevAndShort() {
        assertThatThrownBy(() -> SecretsValidator.validate(null, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> SecretsValidator.validate(SecretsValidator.DEV_SECRET, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> SecretsValidator.validate("short", false)).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void nonLocalAcceptsStrongSecret() {
        assertThatCode(() -> SecretsValidator.validate("x".repeat(40), false)).doesNotThrowAnyException();
    }
}
