package com.spenticals.config.properties;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.env.MapPropertySource;
import org.springframework.core.env.PropertySource;
import org.springframework.core.env.StandardEnvironment;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.core.io.ClassPathResource;

class SecurityPropertiesBindingTest {

    private SpenticalsProperties bind(String yamlFile, Map<String, Object> overrides) throws Exception {
        StandardEnvironment env = new StandardEnvironment();
        env.getPropertySources().remove(StandardEnvironment.SYSTEM_ENVIRONMENT_PROPERTY_SOURCE_NAME);
        env.getPropertySources().remove(StandardEnvironment.SYSTEM_PROPERTIES_PROPERTY_SOURCE_NAME);
        env.getPropertySources().addFirst(new MapPropertySource("overrides", overrides));
        if (yamlFile != null) {
            for (PropertySource<?> ps : new YamlPropertySourceLoader().load(yamlFile, new ClassPathResource(yamlFile))) {
                env.getPropertySources().addLast(ps);
            }
        }
        return new Binder(ConfigurationPropertySources.get(env), new org.springframework.boot.context.properties.bind.PropertySourcesPlaceholdersResolver(env))
                .bind("spenticals", SpenticalsProperties.class)
                .orElseGet(SpenticalsProperties::new);
    }

    @Test
    void baseConfigDefaultsAreSecure() throws Exception {
        SpenticalsProperties p = bind("application.yml", Map.of("JWT_SECRET", "x", "CORS_ALLOWED_ORIGINS", "https://a.example"));
        assertThat(p.getSecurity().isExposeDevCodes()).isFalse();
        assertThat(p.getSecurity().getOtpMaxAttempts()).isEqualTo(5);
    }

    @Test
    void localProfileEnablesDevCodes() throws Exception {
        SpenticalsProperties p = bind("application-local.yml", Map.of());
        assertThat(p.getSecurity().isExposeDevCodes()).isTrue();
    }

    @Test
    void envOverridesAreHonoured() throws Exception {
        SpenticalsProperties p = bind("application.yml",
                Map.of("EXPOSE_DEV_CODES", "true", "OTP_MAX_ATTEMPTS", "3", "JWT_SECRET", "x", "CORS_ALLOWED_ORIGINS", "https://a.example"));
        assertThat(p.getSecurity().isExposeDevCodes()).isTrue();
        assertThat(p.getSecurity().getOtpMaxAttempts()).isEqualTo(3);
    }
}
