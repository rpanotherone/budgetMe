package com.spenticals.groups.service;

import com.spenticals.auth.service.VerificationCodeStore;
import com.spenticals.common.exception.TooManyRequestsException;
import com.spenticals.config.properties.SpenticalsProperties;
import java.time.Duration;
import java.util.UUID;
import org.springframework.stereotype.Component;

/**
 * Rate limit of {@code POST /groups/join}, on the same atomic fixed-window counters as the login lockout (Redis in
 * production, memory in local dev; the Redis store hashes everything after the first colon, so no user id or IP is
 * stored in clear). Every attempt counts, successful or not, per user and per client IP. A store failure propagates
 * (fail closed, 503).
 */
@Component
public class GroupJoinThrottle {

    private static final String PREFIX = "group-join:";

    private final VerificationCodeStore store;
    private final SpenticalsProperties.GroupJoinThrottle config;

    public GroupJoinThrottle(VerificationCodeStore store, SpenticalsProperties properties) {
        this.store = store;
        this.config = properties.getSecurity().getGroupJoinThrottle();
    }

    /** Counts one attempt; throws {@link TooManyRequestsException} (429 + Retry-After) over the limit. */
    public void begin(UUID userId, String clientIp) {
        if (!config.isEnabled()) {
            return;
        }
        Duration window = Duration.ofMinutes(config.getWindowMinutes());
        String userKey = PREFIX + "user|" + userId;
        String ipKey = PREFIX + "ip|" + (clientIp == null || clientIp.isBlank() ? "unknown" : clientIp);
        long perUser = store.increment(userKey, window);
        long perIp = store.increment(ipKey, window); // counted even when the user limit already trips
        if (perUser > config.getMaxAttemptsPerUser() || perIp > config.getMaxAttemptsPerIp()) {
            String blockedKey = perUser > config.getMaxAttemptsPerUser() ? userKey : ipKey;
            long retryAfter = store.remainingTtl(blockedKey)
                    .map(left -> Math.max(1L, (left.toMillis() + 999) / 1000))
                    .orElse(window.toSeconds());
            throw new TooManyRequestsException("Too many attempts to join a group. Try again later.", retryAfter);
        }
    }
}
