package com.spenticals.config;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.env.EnvironmentPostProcessor;
import org.springframework.core.Ordered;
import org.springframework.core.env.ConfigurableEnvironment;
import org.springframework.core.env.Profiles;

/**
 * Fails startup outside the "local" profile when required settings are missing (blank or an unresolved
 * {@code ${...}} placeholder) or the JWT secret is weak / the known dev value. Runs as an
 * EnvironmentPostProcessor (after config files are loaded, before any bean, DataSource or JPA init)
 * and reports every problem in ONE message, naming the environment variables.
 */
public class SecretsValidator implements EnvironmentPostProcessor, Ordered {

    static final String DEV_SECRET = "spenticals-local-dev-secret-change-me";
    static final int MIN_SECRET_LENGTH = 32;
    static final String JWT_KEY = "spenticals.security.jwt.secret";

    /** property key -> env var name that supplies it. */
    static final Map<String, String> REQUIRED = new LinkedHashMap<>();
    static {
        REQUIRED.put("spring.datasource.url", "DB_URL");
        REQUIRED.put("spring.datasource.username", "DB_USERNAME");
        REQUIRED.put("spring.datasource.password", "DB_PASSWORD");
        REQUIRED.put(JWT_KEY, "JWT_SECRET");
        REQUIRED.put("spenticals.security.cors.allowed-origins", "CORS_ALLOWED_ORIGINS");
    }

    @Override
    public int getOrder() {
        return Ordered.LOWEST_PRECEDENCE;
    }

    @Override
    public void postProcessEnvironment(ConfigurableEnvironment environment, SpringApplication application) {
        String storeError = validateStoreType(environment);
        if (storeError != null) {
            throw new IllegalStateException(storeError);
        }
        String throttleError = validateLoginThrottle(environment);
        if (throttleError != null) {
            throw new IllegalStateException(throttleError);
        }
        String cooldownError = validateOtpCooldown(environment);
        if (cooldownError != null) {
            throw new IllegalStateException(cooldownError);
        }
        if (environment.acceptsProfiles(Profiles.of("local"))) {
            return;
        }
        List<String> problems = validate(environment);
        if (!problems.isEmpty()) {
            throw new IllegalStateException("Invalid configuration for non-local profile. "
                    + String.join("; ", problems) + ". Set these environment variables (see backend/.env.example).");
        }
    }

    /** Error message when spenticals.stores.type is unsupported, else null (checked in every profile). */
    static String validateStoreType(ConfigurableEnvironment env) {
        String v = env.getProperty("spenticals.stores.type");
        if (v == null || v.equals("redis") || v.equals("memory")) {
            return null;
        }
        return "Invalid value '" + v + "' for spenticals.stores.type (env SPENTICALS_STORES_TYPE). Allowed values: redis, memory.";
    }

    static final String COOLDOWN_KEY = "spenticals.security.otp-resend-cooldown-seconds";
    static final int OTP_TTL_SECONDS = 600;

    /** Error message when the OTP resend cooldown is not an integer in 0..OTP TTL, else null (every profile). */
    static String validateOtpCooldown(ConfigurableEnvironment env) {
        String v = env.getProperty(COOLDOWN_KEY);
        if (v == null || v.isBlank()) {
            return null;
        }
        try {
            int seconds = Integer.parseInt(v.trim());
            if (seconds >= 0 && seconds <= OTP_TTL_SECONDS) {
                return null;
            }
        } catch (NumberFormatException ignored) {
            // fall through
        }
        return "Invalid value '" + v + "' for " + COOLDOWN_KEY + " (env OTP_RESEND_COOLDOWN_SECONDS). "
                + "Allowed: a whole number of seconds from 0 (disabled) to " + OTP_TTL_SECONDS + ".";
    }

    static final String[] THROTTLE_KEYS = {
        "spenticals.security.login-throttle.window-minutes",
        "spenticals.security.login-throttle.max-failures-per-identifier-ip",
        "spenticals.security.login-throttle.max-failures-per-identifier",
        "spenticals.security.login-throttle.max-failures-per-ip",
    };

    /** Error message when a login-throttle number is not a whole number > 0, else null (every profile). */
    static String validateLoginThrottle(ConfigurableEnvironment env) {
        for (String key : THROTTLE_KEYS) {
            String v = env.getProperty(key);
            if (v == null || v.isBlank()) {
                continue;
            }
            try {
                if (Integer.parseInt(v.trim()) > 0) {
                    continue;
                }
            } catch (NumberFormatException ignored) {
                // fall through
            }
            return "Invalid value '" + v + "' for " + key + " (LOGIN_* environment variable). Allowed: a whole number > 0.";
        }
        return null;
    }

    /** Returns human readable problems; empty when the configuration is valid. */
    static List<String> validate(ConfigurableEnvironment env) {
        List<String> missing = new ArrayList<>();
        String jwt = null;
        for (Map.Entry<String, String> e : REQUIRED.entrySet()) {
            String value = read(env, e.getKey());
            if (value == null) {
                missing.add(e.getValue());
            } else if (JWT_KEY.equals(e.getKey())) {
                jwt = value;
            }
        }
        List<String> problems = new ArrayList<>();
        if (!missing.isEmpty()) {
            problems.add("Missing required environment variable(s): " + String.join(", ", missing)
                    + (missing.contains("JWT_SECRET") ? " (JWT_SECRET must be set)" : ""));
        }
        if (jwt != null) {
            if (DEV_SECRET.equals(jwt)) {
                problems.add("JWT_SECRET must not be the built-in dev secret outside the local profile");
            } else if (jwt.length() < MIN_SECRET_LENGTH) {
                problems.add("JWT_SECRET must be at least " + MIN_SECRET_LENGTH + " characters outside the local profile");
            }
        }
        return problems;
    }

    /** Value, or null when absent, blank or containing an unresolved placeholder. */
    private static String read(ConfigurableEnvironment env, String key) {
        String v;
        try {
            v = env.getProperty(key);
        } catch (IllegalArgumentException unresolvedPlaceholder) {
            return null;
        }
        if (v == null || v.isBlank() || v.contains("${")) {
            return null;
        }
        return v;
    }
}
