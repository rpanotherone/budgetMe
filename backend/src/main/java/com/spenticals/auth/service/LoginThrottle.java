package com.spenticals.auth.service;

import com.spenticals.common.exception.TooManyRequestsException;
import com.spenticals.config.properties.SpenticalsProperties;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;

/**
 * Minimal failed-login lockout (BE-042), created by {@code AuthServiceImpl}. Three fixed-window counters on the store's atomic {@code increment}, all with
 * hashed keys (the Redis store hashes everything after the first colon, so no raw username or IP is stored):
 * <ul>
 *   <li>identifier + client IP (the normal limit, default 10 per 15 min): reserved ATOMICALLY before the password is
 *       checked, so a burst of concurrent guesses can never evaluate more than the limit; a success deletes it;</li>
 *   <li>identifier alone (default 50): backstop against distributed guessing of one account;</li>
 *   <li>client IP alone (default 100): spraying many usernames.</li>
 * </ul>
 * The identifier and IP counters count FAILED attempts only (wrong password, unknown, inactive: identical, so no
 * enumeration oracle) and are checked before the password; a correct password during lockout is refused too. The lock
 * lasts until the end of the fixed window. Store failures propagate (fail closed, 503).
 */
class LoginThrottle {

    private static final String PREFIX = "login-fail:";

    private final VerificationCodeStore store;
    private final SpenticalsProperties.LoginThrottle config;
    private final Duration windowOverride;

    LoginThrottle(VerificationCodeStore store, SpenticalsProperties properties) {
        this(store, properties, null);
    }

    /** {@code windowOverride} is for tests that need a window shorter than one minute. */
    LoginThrottle(VerificationCodeStore store, SpenticalsProperties properties, Duration windowOverride) {
        this.windowOverride = windowOverride;
        this.store = store;
        this.config = properties.getSecurity().getLoginThrottle();
    }

    boolean enabled() {
        return config.isEnabled();
    }

    /** Throws {@link TooManyRequestsException} when locked; otherwise reserves an attempt of the pair counter. */
    void begin(String identifier, String ip) {
        if (!enabled()) {
            return;
        }
        List<String> locked = new ArrayList<>();
        if (store.getCounter(identifierKey(identifier)) >= config.getMaxFailuresPerIdentifier()) {
            locked.add(identifierKey(identifier));
        }
        if (store.getCounter(ipKey(ip)) >= config.getMaxFailuresPerIp()) {
            locked.add(ipKey(ip));
        }
        if (locked.isEmpty()) {
            long n = store.increment(pairKey(identifier, ip), window());
            if (n > config.getMaxFailuresPerIdentifierIp()) {
                locked.add(pairKey(identifier, ip));
            }
        }
        if (!locked.isEmpty()) {
            throw tooMany(locked);
        }
    }

    void recordFailure(String identifier, String ip) {
        if (!enabled()) {
            return;
        }
        store.increment(identifierKey(identifier), window());
        store.increment(ipKey(ip), window());
    }

    /** Success: only the identifier+IP counter is reset; the other two expire with their window. */
    void recordSuccess(String identifier, String ip) {
        if (enabled()) {
            store.remove(pairKey(identifier, ip));
        }
    }

    private TooManyRequestsException tooMany(List<String> keys) {
        long retryAfter = keys.stream()
                .map(k -> store.remainingTtl(k).map(d -> Math.max(1L, (d.toMillis() + 999) / 1000)).orElse(
                        window().toSeconds()))
                .max(Long::compare).orElse(window().toSeconds());
        long minutes = Math.max(1L, (retryAfter + 59) / 60);
        return new TooManyRequestsException("Too many failed login attempts. Try again in " + minutes
                + (minutes == 1 ? " minute." : " minutes."), retryAfter);
    }

    private Duration window() {
        return windowOverride != null ? windowOverride : Duration.ofMinutes(config.getWindowMinutes());
    }

    private static String pairKey(String identifier, String ip) {
        return PREFIX + "pair|" + identifier + "|" + ip;
    }

    private static String identifierKey(String identifier) {
        return PREFIX + "id|" + identifier;
    }

    private static String ipKey(String ip) {
        return PREFIX + "ip|" + ip;
    }
}
