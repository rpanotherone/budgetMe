package com.budgetme.auth.service;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

/**
 * Redis-backed refresh sessions. Key: {@code budgetme:refresh:<sha256(token)>} (raw token never stored), value:
 * {@code expiresAtEpochSeconds|userId|email} (email last, split with limit 3, so a pipe in the email is safe), TTL = time until the session expires. Rotation/logout semantics match the
 * in-memory store: consume is an atomic GETDEL (one-time use), revoke deletes.
 */
@Component
@ConditionalOnProperty(name = "budgetme.stores.type", havingValue = "redis", matchIfMissing = true)
public class RedisRefreshTokenStore implements RefreshTokenStore {

    static final String PREFIX = "budgetme:refresh:";

    private final SecureRandom secureRandom = new SecureRandom();
    private final StringRedisTemplate redis;

    public RedisRefreshTokenStore(StringRedisTemplate redis) {
        this.redis = redis;
    }

    static String redisKey(String token) {
        return PREFIX + RedisKeys.sha256Hex(token);
    }

    @Override
    public String create(UUID userId, String email, Instant expiresAt) {
        byte[] bytes = new byte[48];
        secureRandom.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        Duration ttl = Duration.between(Instant.now(), expiresAt);
        if (!ttl.isNegative() && !ttl.isZero()) {
            redis.opsForValue().set(redisKey(token), expiresAt.getEpochSecond() + "|" + userId + "|" + email, ttl);
        }
        return token;
    }

    @Override
    public Optional<RefreshTokenSession> consume(String refreshToken) {
        String value = redis.opsForValue().getAndDelete(redisKey(refreshToken));
        if (value == null) {
            return Optional.empty();
        }
        // Corrupt value: fail closed (invalid session -> 401), never an exception.
        try {
            String[] parts = value.split("\\|", 3);
            if (parts.length != 3) {
                return Optional.empty();
            }
            Instant expiresAt = Instant.ofEpochSecond(Long.parseLong(parts[0]));
            if (expiresAt.isBefore(Instant.now())) {
                return Optional.empty();
            }
            return Optional.of(new RefreshTokenSession(UUID.fromString(parts[1]), parts[2], expiresAt));
        } catch (RuntimeException corrupt) {
            return Optional.empty();
        }
    }

    @Override
    public void revoke(String refreshToken) {
        redis.delete(redisKey(refreshToken));
    }
}
