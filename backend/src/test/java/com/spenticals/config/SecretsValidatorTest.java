package com.spenticals.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.config.properties.SpenticalsProperties;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.env.MapPropertySource;
import org.springframework.mock.env.MockEnvironment;

class SecretsValidatorTest {

    private static final Map<String, String> VALID = Map.of(
            "spring.datasource.url", "jdbc:postgresql://h:5432/d",
            "spring.datasource.username", "u",
            "spring.datasource.password", "p",
            "spenticals.security.jwt.secret", "z".repeat(40),
            "spenticals.security.cors.allowed-origins", "https://app.example.com");

    private static MockEnvironment env(Map<String, String> props, String... profiles) {
        MockEnvironment e = new MockEnvironment();
        props.forEach(e::setProperty);
        e.setActiveProfiles(profiles);
        return e;
    }

    private static Map<String, String> without(String key) {
        Map<String, String> m = new HashMap<>(VALID);
        m.remove(key);
        return m;
    }

    private static void run(MockEnvironment e) {
        new SecretsValidator().postProcessEnvironment(e, new SpringApplication());
    }

    @Test
    void validProdConfigPasses() {
        MockEnvironment e = env(VALID, "prod");
        assertThat(SecretsValidator.validate(e)).isEmpty();
        assertThatCode(() -> run(e)).doesNotThrowAnyException();
    }

    @Test
    void localProfileIsUnaffected() {
        assertThatCode(() -> run(env(Map.of(), "local"))).doesNotThrowAnyException();
        assertThatCode(() -> run(env(Map.of("spenticals.security.jwt.secret", SecretsValidator.DEV_SECRET), "prod", "local")))
                .doesNotThrowAnyException();
    }

    @Test
    void profileNameIsCaseSensitive() {
        assertThatThrownBy(() -> run(env(Map.of(), "LOCAL"))).isInstanceOf(IllegalStateException.class);
    }

    @Test
    void everyMissingVarListedInOneMessage() {
        assertThatThrownBy(() -> run(env(Map.of(), "prod")))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("DB_URL").hasMessageContaining("DB_USERNAME").hasMessageContaining("DB_PASSWORD")
                .hasMessageContaining("JWT_SECRET").hasMessageContaining("CORS_ALLOWED_ORIGINS");
    }

    @ParameterizedTest
    @ValueSource(strings = {"spring.datasource.url", "spring.datasource.username", "spring.datasource.password",
            "spenticals.security.jwt.secret", "spenticals.security.cors.allowed-origins"})
    void eachMissingVarIsNamedAndOthersAreNot(String key) {
        List<String> problems = SecretsValidator.validate(env(without(key), "prod"));
        assertThat(problems).hasSize(1);
        String name = SecretsValidator.REQUIRED.get(key);
        assertThat(problems.get(0)).contains(name);
        List<String> others = new ArrayList<>(SecretsValidator.REQUIRED.values());
        others.remove(name);
        // JWT_SECRET legitimately appears in its own hint only
        others.forEach(o -> assertThat(problems.get(0)).doesNotContain(o));
    }

    @ParameterizedTest
    @ValueSource(strings = {"", " ", "\t\n"})
    void blankIsMissing(String blank) {
        Map<String, String> m = new HashMap<>(VALID);
        m.put("spring.datasource.url", blank);
        m.put("spenticals.security.jwt.secret", blank);
        assertThat(SecretsValidator.validate(env(m, "prod")).get(0))
                .contains("DB_URL").contains("JWT_SECRET").contains("must be set");
    }

    @Test
    void unresolvedPlaceholderLiteralIsMissing() {
        Map<String, String> m = new HashMap<>(VALID);
        m.put("spring.datasource.url", "${DB_URL}");
        m.put("spenticals.security.cors.allowed-origins", "${CORS_ALLOWED_ORIGINS}");
        assertThat(SecretsValidator.validate(env(m, "prod")).get(0))
                .contains("DB_URL").contains("CORS_ALLOWED_ORIGINS").doesNotContain("JWT_SECRET");
    }

    @Test
    void placeholderPointingToUndefinedPropertyIsMissing() {
        MockEnvironment e = env(VALID, "prod");
        e.getPropertySources().addFirst(new MapPropertySource("x", Map.of("spring.datasource.url", "${NOPE_NOT_DEFINED}")));
        assertThat(SecretsValidator.validate(e).get(0)).contains("DB_URL");
    }

    @Test
    void devSecretAndShortSecretRejectedBoundaryAt32() {
        Map<String, String> m = new HashMap<>(VALID);
        m.put("spenticals.security.jwt.secret", SecretsValidator.DEV_SECRET);
        assertThat(SecretsValidator.validate(env(m, "prod"))).singleElement().asString().contains("dev secret");
        m.put("spenticals.security.jwt.secret", "a".repeat(31));
        assertThat(SecretsValidator.validate(env(m, "prod"))).singleElement().asString().contains("32");
        m.put("spenticals.security.jwt.secret", "a".repeat(32));
        assertThat(SecretsValidator.validate(env(m, "prod"))).isEmpty();
    }

    @Test
    void jwtSecretHasNoInCodeDefault() {
        assertThat(new SpenticalsProperties().getSecurity().getJwt().getSecret()).isNullOrEmpty();
    }

    // ---- real Spring Boot startup: real config loading + real binding ----

    @Configuration
    @EnableConfigurationProperties(SpenticalsProperties.class)
    static class MinimalApp {
    }

    private static ConfigurableApplicationContext start(Map<String, Object> props) {
        return new SpringApplicationBuilder(MinimalApp.class)
                .web(WebApplicationType.NONE).properties(props).run();
    }

    @Test
    void realStartupProdWithNothingSetFailsWithSingleClearMessage() {
        assertThatThrownBy(() -> start(Map.of("SPRING_PROFILES_ACTIVE", "prod")))
                .hasMessageContaining("DB_URL").hasMessageContaining("DB_USERNAME").hasMessageContaining("DB_PASSWORD")
                .hasMessageContaining("JWT_SECRET").hasMessageContaining("CORS_ALLOWED_ORIGINS");
    }

    @Test
    void realStartupProdCorsMissingFails() {
        assertThatThrownBy(() -> start(Map.of("SPRING_PROFILES_ACTIVE", "prod", "DB_URL", "jdbc:x", "DB_USERNAME", "u",
                "DB_PASSWORD", "p", "JWT_SECRET", "z".repeat(40))))
                .hasMessageContaining("CORS_ALLOWED_ORIGINS").hasMessageNotContaining("DB_URL");
    }

    @Test
    void realStartupProdValidBindsRealValues() {
        try (ConfigurableApplicationContext ctx = start(Map.of("SPRING_PROFILES_ACTIVE", "prod", "DB_URL", "jdbc:x",
                "DB_USERNAME", "u", "DB_PASSWORD", "p", "JWT_SECRET", "z".repeat(40),
                "CORS_ALLOWED_ORIGINS", "https://app.example.com"))) {
            SpenticalsProperties p = ctx.getBean(SpenticalsProperties.class);
            assertThat(p.getSecurity().getJwt().getSecret()).isEqualTo("z".repeat(40));
            assertThat(p.getSecurity().getCors().getAllowedOrigins()).containsExactly("https://app.example.com");
        }
    }

    @Test
    void realStartupLocalWithNoEnvStartsWithDevDefaults() {
        try (ConfigurableApplicationContext ctx = start(Map.of())) {
            assertThat(ctx.getBean(SpenticalsProperties.class).getSecurity().getJwt().getSecret())
                    .isEqualTo(SecretsValidator.DEV_SECRET);
        }
    }
}
