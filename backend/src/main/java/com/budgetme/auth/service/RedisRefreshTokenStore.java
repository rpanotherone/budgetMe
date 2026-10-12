package com.budgetme.auth.service;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

/**
 * Redis-backed refresh sessions. Key: {@code budgetme:refresh:<sha256(token)>} (raw token never stored), value:
 * {@code expiresAtEpochSeconds|userId} (no email/PII), TTL = time until the session expires. A per-user index {@code budgetme:refresh-user:<sha256(userId)>} (set of token hashes) supports revoke-all. Values written by older
 * builds ({@code epoch|userId|email}) no longer parse and fail closed (401, the user logs in again). Rotation/logout
 * semantics match the in-memory store: consume is an atomic GETDEL (one-time use), revoke deletes.
 */
@Component
@ConditionalOnProperty(name = "budgetme.stores.type", havingValue = "redis", matchIfMissing = true)
public class RedisRefreshTokenStore implements RefreshTokenStore {

    static final String PREFIX = "budgetme:refresh:";
    /** Per-user index: set of sha256(token) members, so all of a user's sessions can be revoked at once. */
    static final String USER_INDEX_PREFIX = "budgetme:refresh-user:";

    private final SecureRandom secureRandom = new SecureRandom();
    private final StringRedisTemplate redis;

    public RedisRefreshTokenStore(StringRedisTemplate redis) {
        this.redis = redis;
    }

    static String redisKey(String token) {
        return PREFIX + RedisKeys.sha256Hex(token);
    }

    static String userIndexKey(UUID userId) {
        return USER_INDEX_PREFIX + RedisKeys.sha256Hex(userId.toString());
    }

    @Override
    public String create(UUID userId, Instant expiresAt) {
        byte[] bytes = new byte[48];
        secureRandom.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        Duration ttl = Duration.between(Instant.now(), expiresAt);
        if (!ttl.isNegative() && !ttl.isZero()) {
            redis.opsForValue().set(redisKey(token), expiresAt.getEpochSecond() + "|" + userId, ttl);
            String index = userIndexKey(userId);
            redis.opsForSet().add(index, RedisKeys.sha256Hex(token));
            // all sessions share the same lifetime, so the newest one keeps the index alive long enough
            redis.expire(index, ttl);
        }
        return token;
    }

    @Override
    public Optional<RefreshTokenSession> consume(String refreshToken) {
        return parse(refreshToken, redis.opsForValue().getAndDelete(redisKey(refreshToken)));
    }

    @Override
    public void revoke(String refreshToken) {
        // GETDEL (not DEL) so the owner is known and the per-user index can be kept clean.
        parse(refreshToken, redis.opsForValue().getAndDelete(redisKey(refreshToken)));
    }

    @Override
    public void revokeAllForUser(UUID userId) {
        String index = userIndexKey(userId);
        Set<String> hashes = redis.opsForSet().members(index);
        if (hashes != null) {
            for (String hash : hashes) {
                redis.delete(PREFIX + hash);
            }
        }
        redis.delete(index);
    }

    /** Parses a consumed value and drops the token from the user's index. Corrupt value: fail closed, no exception. */
    private Optional<RefreshTokenSession> parse(String refreshToken, String value) {
        if (value == null) {
            return Optional.empty();
        }
        try {
            String[] parts = value.split("\\|", -1);
            if (parts.length != 2) {
                return Optional.empty();
            }
            Instant expiresAt = Instant.ofEpochSecond(Long.parseLong(parts[0]));
            UUID userId = UUID.fromString(parts[1]);
            redis.opsForSet().remove(userIndexKey(userId), RedisKeys.sha256Hex(refreshToken));
            if (expiresAt.isBefore(Instant.now())) {
                return Optional.empty();
            }
            return Optional.of(new RefreshTokenSession(userId, expiresAt));
        } catch (IllegalArgumentException | ArithmeticException | java.time.DateTimeException corrupt) {
            return Optional.empty();
        }
    }
}
