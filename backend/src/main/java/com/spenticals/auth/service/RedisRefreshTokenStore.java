package com.spenticals.auth.service;

import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import com.spenticals.common.exception.SessionStoreUnavailableException;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Component;

/**
 * Redis-backed refresh sessions. Key: {@code spenticals:refresh:<sha256(token)>} (raw token never stored), value:
 * {@code expiresAtEpochSeconds|userId} (no email/PII), TTL = time until the session expires. A per-user index
 * {@code spenticals:refresh-user:<sha256(userId)>} (set of token hashes, TTL = the MAXIMUM of its sessions' TTLs) supports revoke-all; create and
 * revoke-all are single Lua scripts (atomic). Values written by older
 * builds ({@code epoch|userId|email}) no longer parse and fail closed (401, the user logs in again). Rotation/logout
 * semantics match the in-memory store: consume is an atomic GETDEL (one-time use), revoke deletes.
 */
@Component
@ConditionalOnProperty(name = "spenticals.stores.type", havingValue = "redis", matchIfMissing = true)
public class RedisRefreshTokenStore implements RefreshTokenStore {

    static final String PREFIX = "spenticals:refresh:";
    /** Per-user index: set of sha256(token) members, so all of a user's sessions can be revoked at once. */
    static final String USER_INDEX_PREFIX = "spenticals:refresh-user:";

    /** Script result meaning "the per-user index key holds a value of the wrong type": nothing was written/deleted. */
    static final long WRONG_TYPE = -1;

    // Atomically: refuse (before ANY write) if the index key has a foreign type; else SET token + SADD index + set the
    // index TTL to the MAXIMUM of its current TTL and the session TTL (PTTL is -1 for a fresh set, hence the '<').
    // The index lives as long as the longest-lived session, one hash per login.
    static final DefaultRedisScript<Long> CREATE_SCRIPT = new DefaultRedisScript<>(
            "local t = redis.call('TYPE', KEYS[2]).ok "
                    + "if t ~= 'none' and t ~= 'set' then return -1 end "
                    + "redis.call('SET', KEYS[1], ARGV[1], 'PX', ARGV[2]) "
                    + "redis.call('SADD', KEYS[2], ARGV[3]) "
                    + "if redis.call('PTTL', KEYS[2]) < tonumber(ARGV[2]) then redis.call('PEXPIRE', KEYS[2], ARGV[2]) end "
                    + "return 1",
            Long.class);

    // Atomically: refuse (before deleting anything) if the index key has a foreign type; else read the index, delete
    // every listed token key and the index. A concurrent create is ordered fully before (and then revoked) or fully
    // after (and then survives, as it should) this script.
    // NOTE: the token keys (ARGV[1] .. hash) are built inside the script and not declared in KEYS, so this is NOT
    // Redis-Cluster-safe. Standalone Redis is assumed; Cluster would need hash-tagged keys (e.g. {userId} in both the
    // index and the token keys).
    static final DefaultRedisScript<Long> REVOKE_ALL_SCRIPT = new DefaultRedisScript<>(
            "local t = redis.call('TYPE', KEYS[1]).ok "
                    + "if t ~= 'none' and t ~= 'set' then return -1 end "
                    + "local m = redis.call('SMEMBERS', KEYS[1]) "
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
            Long result = redis.execute(CREATE_SCRIPT, List.of(redisKey(token), userIndexKey(userId)),
                    expiresAt.getEpochSecond() + "|" + userId, String.valueOf(ttl.toMillis()),
                    RedisKeys.sha256Hex(token));
            requireWritable(result, userIndexKey(userId));
        }
        return token;
    }

    @Override
    public Optional<RefreshTokenSession> consume(String refreshToken) {
        return parse(refreshToken, redis.opsForValue().getAndDelete(redisKey(refreshToken)), false);
    }

    @Override
    public void revoke(String refreshToken) {
        // GETDEL (not DEL) so the owner is known and the per-user index can be kept clean.
        // Strict: a corrupted index answers 503 (the token itself is already gone, so a retried logout is a no-op 200).
        parse(refreshToken, redis.opsForValue().getAndDelete(redisKey(refreshToken)), true);
    }

    @Override
    public void revokeAllForUser(UUID userId) {
        requireWritable(redis.execute(REVOKE_ALL_SCRIPT, List.of(userIndexKey(userId)), PREFIX), userIndexKey(userId));
    }

    /**
     * Drops the token from the user's index. A stale member is harmless (revoke-all just deletes a missing key), so for
     * rotation ({@code strict=false}) a corrupted index is ignored; for logout ({@code strict=true}) it is reported as 503.
     */
    private void dropFromIndex(UUID userId, String refreshToken, boolean strict) {
        try {
            redis.opsForSet().remove(userIndexKey(userId), RedisKeys.sha256Hex(refreshToken));
        } catch (org.springframework.data.redis.RedisSystemException wrongTypeOrServerError) {
            if (strict) {
                logCorruptIndex(userIndexKey(userId));
                throw new SessionStoreUnavailableException("Refresh session index unavailable");
            }
        }
    }

    private static void requireWritable(Long scriptResult, String indexKey) {
        if (scriptResult != null && scriptResult == WRONG_TYPE) {
            // Nothing was written or deleted. 503 with the generic message (no key names leak to the client).
            logCorruptIndex(indexKey);
            throw new SessionStoreUnavailableException("Refresh session index has an unexpected type");
        }
    }

    private static void logCorruptIndex(String indexKey) {
        // The key name only contains sha256(userId): no raw identifiers.
        org.slf4j.LoggerFactory.getLogger(RedisRefreshTokenStore.class)
                .error("Refresh session index has an unexpected type (key {})", indexKey);
    }

    /** Parses a consumed value and drops the token from the user's index. Corrupt value: fail closed, no exception. */
    private Optional<RefreshTokenSession> parse(String refreshToken, String value, boolean strictIndex) {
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
            dropFromIndex(userId, refreshToken, strictIndex);
            if (expiresAt.isBefore(Instant.now())) {
                return Optional.empty();
            }
            return Optional.of(new RefreshTokenSession(userId, expiresAt));
        } catch (IllegalArgumentException | ArithmeticException | java.time.DateTimeException corrupt) {
            return Optional.empty();
        }
    }
}
