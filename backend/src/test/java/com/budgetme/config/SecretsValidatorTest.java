package com.budgetme.config;

import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.budgetme.config.properties.BudgetMeProperties;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.mock.env.MockEnvironment;

class SecretsValidatorTest {

    private static SecretsValidator validatorFor(String secret, String... profiles) {
        BudgetMeProperties p = new BudgetMeProperties();
        p.getSecurity().getJwt().setSecret(secret);
        MockEnvironment env = new MockEnvironment();
        env.setActiveProfiles(profiles);
        return new SecretsValidator(p, env);
    }

    @Test
    void localAllowsDevSecret() {
        assertThatCode(() -> SecretsValidator.validate(SecretsValidator.DEV_SECRET, true)).doesNotThrowAnyException();
    }

    @Test
    void localAllowsNullBlankAndShort() {
        assertThatCode(() -> SecretsValidator.validate(null, true)).doesNotThrowAnyException();
        assertThatCode(() -> SecretsValidator.validate("  ", true)).doesNotThrowAnyException();
        assertThatCode(() -> SecretsValidator.validate("x", true)).doesNotThrowAnyException();
    }

    @Test
    void nonLocalRejectsMissingDevAndShort() {
        assertThatThrownBy(() -> SecretsValidator.validate(null, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> SecretsValidator.validate(SecretsValidator.DEV_SECRET, false)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> SecretsValidator.validate("short", false)).isInstanceOf(IllegalStateException.class);
    }

    @ParameterizedTest
    @ValueSource(strings = {"", " ", "   ", "\t\n"})
    void nonLocalRejectsBlank(String s) {
        assertThatThrownBy(() -> SecretsValidator.validate(s, false))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("must be set");
    }

    @Test
    void nonLocalRejectsDevSecretWithDedicatedMessage() {
        assertThatThrownBy(() -> SecretsValidator.validate(SecretsValidator.DEV_SECRET, false))
                .hasMessageContaining("dev secret");
    }

    @Test
    void lengthBoundary31Rejected32Accepted() {
        assertThatThrownBy(() -> SecretsValidator.validate("a".repeat(31), false))
                .isInstanceOf(IllegalStateException.class).hasMessageContaining("32");
        assertThatCode(() -> SecretsValidator.validate("a".repeat(32), false)).doesNotThrowAnyException();
        assertThatCode(() -> SecretsValidator.validate("a".repeat(33), false)).doesNotThrowAnyException();
    }

    @Test
    void whitespacePaddedSecretCountsRawLength() {
        // documents current behaviour: no trimming, 32 chars incl. spaces is accepted
        assertThatCode(() -> SecretsValidator.validate(" ".repeat(10) + "a".repeat(22), false)).doesNotThrowAnyException();
    }

    @Test
    void nonLocalAcceptsStrongSecret() {
        assertThatCode(() -> SecretsValidator.validate("x".repeat(40), false)).doesNotThrowAnyException();
    }

    @Test
    void instanceValidationByProfiles() {
        String dev = SecretsValidator.DEV_SECRET;
        assertThatCode(() -> validatorFor(dev, "local").validate()).doesNotThrowAnyException();
        assertThatCode(() -> validatorFor(dev, "prod", "local").validate()).doesNotThrowAnyException();
        assertThatCode(() -> validatorFor(dev, "local", "prod").validate()).doesNotThrowAnyException();
        assertThatCode(() -> validatorFor(null, "local", "test").validate()).doesNotThrowAnyException();
        assertThatThrownBy(() -> validatorFor(dev, "prod").validate()).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> validatorFor(dev, "dev", "staging").validate()).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> validatorFor(null, "prod").validate()).isInstanceOf(IllegalStateException.class);
        assertThatCode(() -> validatorFor("y".repeat(32), "prod").validate()).doesNotThrowAnyException();
    }

    @Test
    void profileNameIsCaseSensitive() {
        assertThatThrownBy(() -> validatorFor(SecretsValidator.DEV_SECRET, "LOCAL").validate())
                .isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> validatorFor(SecretsValidator.DEV_SECRET, "Local").validate())
                .isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> validatorFor(SecretsValidator.DEV_SECRET, "localhost").validate())
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    void noActiveProfilesFallsBackToSpringProfilesActiveProperty() {
        BudgetMeProperties p = new BudgetMeProperties();
        p.getSecurity().getJwt().setSecret(SecretsValidator.DEV_SECRET);
        MockEnvironment env = new MockEnvironment();
        env.setProperty("spring.profiles.active", "local");
        assertThatCode(() -> new SecretsValidator(p, env).validate()).doesNotThrowAnyException();
        MockEnvironment none = new MockEnvironment();
        assertThatThrownBy(() -> new SecretsValidator(p, none).validate()).isInstanceOf(IllegalStateException.class);
    }
}
