package com.spenticals.config;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.io.IOException;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.PropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.core.io.ClassPathResource;

/** Resolves the real application.yml / application-local.yml placeholders against a controlled env map. */
class ConfigResolutionTest {

    private static final Map<String, String> REQUIRED = Map.of(
            "DB_URL", "jdbc:postgresql://h:5432/d",
            "DB_USERNAME", "u",
            "DB_PASSWORD", "p",
            "JWT_SECRET", "z".repeat(40),
            "CORS_ALLOWED_ORIGINS", "https://app.example.com");

    private static final List<String> KEYS = List.of(
            "spring.datasource.url", "spring.datasource.username", "spring.datasource.password",
            "spenticals.security.jwt.secret", "spenticals.security.cors.allowed-origins");

    private static StandardEnvironment env(boolean local, Map<String, String> envVars) throws IOException {
        StandardEnvironment e = new StandardEnvironment();
        e.getPropertySources().remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME);
        e.getPropertySources().remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
        e.getPropertySources().addLast(new MapPropertySource("fakeEnv", new HashMap<String, Object>(envVars)));
        YamlPropertySourceLoader loader = new YamlPropertySourceLoader();
        if (local) {
            for (PropertySource<?> ps : loader.load("local", new ClassPathResource("application-local.yml"))) {
                e.getPropertySources().addLast(ps);
            }
        }
        for (PropertySource<?> ps : loader.load("base", new ClassPathResource("application.yml"))) {
            e.getPropertySources().addLast(ps);
        }
        return e;
    }

    @Test
    void localResolvesAllDevDefaultsWithoutEnv() throws IOException {
        StandardEnvironment e = env(true, Map.of());
        assertThat(e.getProperty("spring.datasource.url")).startsWith("jdbc:postgresql://localhost:5432/");
        assertThat(e.getProperty("spring.datasource.username")).isEqualTo("postgres");
        assertThat(e.getProperty("spring.datasource.password")).isNotBlank();
        assertThat(e.getProperty("spenticals.security.jwt.secret")).isEqualTo(SecretsValidator.DEV_SECRET);
        assertThat(e.getProperty("spenticals.security.cors.allowed-origins")).contains("http://localhost:[*]");
        assertThat(e.getProperty("spenticals.security.expose-dev-codes")).isEqualTo("true");
        KEYS.forEach(k -> assertThat(e.getProperty(k)).as(k).isNotNull());
    }

    @Test
    void baseAloneDoesNotExposeDevCodesByDefault() throws IOException {
        assertThat(env(false, REQUIRED).getProperty("spenticals.security.expose-dev-codes")).isEqualTo("false");
    }

    @Test
    void nonLocalResolvesWhenAllRequiredPresent() throws IOException {
        StandardEnvironment e = env(false, REQUIRED);
        assertThat(e.getProperty("spring.datasource.url")).isEqualTo("jdbc:postgresql://h:5432/d");
        assertThat(e.getProperty("spenticals.security.jwt.secret")).isEqualTo("z".repeat(40));
        assertThat(e.getProperty("spenticals.security.cors.allowed-origins")).isEqualTo("https://app.example.com");
    }

    @ParameterizedTest
    @ValueSource(strings = {"DB_URL", "DB_USERNAME", "DB_PASSWORD", "JWT_SECRET", "CORS_ALLOWED_ORIGINS"})
    void nonLocalFailsForEachMissingRequiredVar(String missing) throws IOException {
        Map<String, String> m = new HashMap<>(REQUIRED);
        m.remove(missing);
        StandardEnvironment e = env(false, m);
        String key = switch (missing) {
            case "DB_URL" -> "spring.datasource.url";
            case "DB_USERNAME" -> "spring.datasource.username";
            case "DB_PASSWORD" -> "spring.datasource.password";
            case "JWT_SECRET" -> "spenticals.security.jwt.secret";
            default -> "spenticals.security.cors.allowed-origins";
        };
        assertThatThrownBy(() -> e.getProperty(key))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Could not resolve placeholder '" + missing + "'");
        KEYS.stream().filter(k -> !k.equals(key)).forEach(k -> assertThat(e.getProperty(k)).as(k).isNotNull());
        // the real startup check must name exactly this variable
        List<String> problems = SecretsValidator.validate(e);
        assertThat(problems).hasSize(1);
        assertThat(problems.get(0)).contains(missing);
    }

    @Test
    void envOverridesWinOverLocalDefaults() throws IOException {
        StandardEnvironment e = env(true, REQUIRED);
        assertThat(e.getProperty("spring.datasource.url")).isEqualTo("jdbc:postgresql://h:5432/d");
        assertThat(e.getProperty("spring.datasource.username")).isEqualTo("u");
        assertThat(e.getProperty("spring.datasource.password")).isEqualTo("p");
        assertThat(e.getProperty("spenticals.security.jwt.secret")).isEqualTo("z".repeat(40));
        assertThat(e.getProperty("spenticals.security.cors.allowed-origins")).isEqualTo("https://app.example.com");
    }

    @Test
    void corsOriginsComeOnlyFromEnvInNonLocal() throws IOException {
        StandardEnvironment e = env(false, Map.of(
                "DB_URL", "x", "DB_USERNAME", "x", "DB_PASSWORD", "x", "JWT_SECRET", "x",
                "CORS_ALLOWED_ORIGINS", "https://a.example.com,https://b.example.com"));
        String v = e.getProperty("spenticals.security.cors.allowed-origins");
        assertThat(v).isEqualTo("https://a.example.com,https://b.example.com");
        assertThat(v).doesNotContain("localhost").doesNotContain("127.0.0.1").doesNotContain("[*]");
    }
}
