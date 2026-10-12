package com.budgetme.config;

import com.budgetme.config.properties.BudgetMeProperties;
import jakarta.annotation.PostConstruct;
import java.util.Arrays;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

/** Fails startup outside the "local" profile if the JWT secret is missing, weak or the known dev value. */
@Component
public class SecretsValidator {

    static final String DEV_SECRET = "budgetme-local-dev-secret-change-me";
    static final int MIN_SECRET_LENGTH = 32;

    private final BudgetMeProperties properties;
    private final Environment environment;

    public SecretsValidator(BudgetMeProperties properties, Environment environment) {
        this.properties = properties;
        this.environment = environment;
    }

    @PostConstruct
    void validate() {
        boolean local = Arrays.asList(environment.getActiveProfiles()).contains("local")
                || environment.getActiveProfiles().length == 0 && "local".equals(environment.getProperty("spring.profiles.active"));
        validate(properties.getSecurity().getJwt().getSecret(), local);
    }

    static void validate(String secret, boolean local) {
        if (local) {
            return;
        }
        if (secret == null || secret.isBlank()) {
            throw new IllegalStateException("JWT_SECRET must be set for non-local profiles");
        }
        if (DEV_SECRET.equals(secret)) {
            throw new IllegalStateException("JWT_SECRET must not be the built-in dev secret outside the local profile");
        }
        if (secret.length() < MIN_SECRET_LENGTH) {
            throw new IllegalStateException("JWT_SECRET must be at least " + MIN_SECRET_LENGTH + " characters outside the local profile");
        }
    }
}
