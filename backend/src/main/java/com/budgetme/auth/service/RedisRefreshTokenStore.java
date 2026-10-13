package com.budgetme.auth.service;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Component;

/**
 * Redis-backed refresh sessions. Key: {@code budgetme:refresh:<sha256(token)>} (raw token never stored), value:
 * {@code expiresAtEpochSeconds|userId} (no email/PII), TTL = time until the session expires. A per-user index
 * {@code budgetme:refresh-user:<sha256(userId)>} (set of token hashes, TTL = newest session) supports revoke-all; create and
 * revoke-all are single Lua scripts (atomic). Values written by older
 * builds ({@code epoch|userId|email}) no longer parse and fail closed (401, the user logs in again). Rotation/logout
 * semantics match the in-memory store: consume is an atomic GETDEL (one-time use), revoke deletes.
 */
@Component
@ConditionalOnProperty(name = "budgetme.stores.type", havingValue = "redis", matchIfMissing = true)
public class RedisRefreshTokenStore implements RefreshTokenStore {

    static final String PREFIX = "budgetme:refresh:";
    /** Per-user index: set of sha256(token) members, so all of a user's sessions can be revoked at once. */
    static final String USER_INDEX_PREFIX = "budgetme:refresh-user:";

    // SET token + SADD index + extend the index TTL to max(existing, session TTL), all in one atomic step. The index
    // lives as long as the newest session, so it holds at most one hash per login of the last session lifetime.
    static final DefaultRedisScript<Long> CREATE_SCRIPT = new DefaultRedisScript<>(
            "redis.call('SET', KEYS[1], ARGV[1], 'PX', ARGV[2]) "
                    + "redis.call('SADD', KEYS[2], ARGV[3]) "
                    + "if redis.call('PTTL', KEYS[2]) < tonumber(ARGV[2]) then redis.call('PEXPIRE', KEYS[2], ARGV[2]) end "
                    + "return 1",
            Long.class);

    // Read the index, delete every listed token key and the index, atomically: a concurrent create is ordered fully
    // before (and then revoked) or fully after (and then survives, as it should) this script.
    static final DefaultRedisScript<Long> REVOKE_ALL_SCRIPT = new DefaultRedisScript<>(
            "local m = redis.call('SMEMBERS', KEYS[1]) "
                    + "for _, h in ipairs(m) do redis.call('DEL', ARGV[1] .. h) end "
                    + "redis.call('DEL', KEYS[1]) "
                    + "return #m",
            Long.class);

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
            redis.execute(CREATE_SCRIPT, List.of(redisKey(token), userIndexKey(userId)),
                    expiresAt.getEpochSecond() + "|" + userId, String.valueOf(ttl.toMillis()),
                    RedisKeys.sha256Hex(token));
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
        redis.execute(REVOKE_ALL_SCRIPT, List.of(userIndexKey(userId)), PREFIX);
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
