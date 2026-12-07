package com.spenticals.auth.service;

import java.time.Duration;
import java.util.List;
import java.util.Optional;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Component;

/**
 * Redis-backed store. Logical keys look like {@code otp:<destination>} / {@code reset:<token>}; the part after the
 * first colon is SHA-256 hashed, so neither raw reset/verification tokens nor emails/phone numbers appear as Redis
 * keys: {@code spenticals:vc:<type>:<sha256>}. Values are whatever the caller stores: AuthServiceImpl stores a keyed
 * hash for OTPs, a user id for reset tokens, and the destination only for otp-verified.
 * Redis failures propagate (no silent fallback to memory).
 */
@Component
@ConditionalOnProperty(name = "spenticals.stores.type", havingValue = "redis", matchIfMissing = true)
public class RedisVerificationCodeStore implements VerificationCodeStore {

    static final String NAMESPACE = "spenticals:vc:";

    // INCR and set the TTL only on creation, in one atomic step (no counter left without expiry).
    static final DefaultRedisScript<Long> INCREMENT_SCRIPT = new DefaultRedisScript<>(
            "local c = redis.call('INCR', KEYS[1]) "
                    + "if c == 1 then redis.call('PEXPIRE', KEYS[1], ARGV[1]) end "
                    + "return c",
            Long.class);

    // Compare-and-delete in one atomic step.
    static final DefaultRedisScript<Long> DELETE_IF_EQUALS_SCRIPT = new DefaultRedisScript<>(
            "if redis.call('GET', KEYS[1]) == ARGV[1] then return redis.call('DEL', KEYS[1]) else return 0 end",
            Long.class);

    private final StringRedisTemplate redis;

    public RedisVerificationCodeStore(StringRedisTemplate redis) {
        this.redis = redis;
    }

    static String redisKey(String key) {
        int i = key.indexOf(':');
        String type = i < 0 ? "k" : key.substring(0, i);
        String rest = i < 0 ? key : key.substring(i + 1);
        return NAMESPACE + type + ":" + RedisKeys.sha256Hex(rest);
    }

    @Override
    public void put(String key, String value, Duration ttl) {
        if (ttl.isZero() || ttl.isNegative()) {
            redis.delete(redisKey(key));
            return;
        }
        redis.opsForValue().set(redisKey(key), value, ttl);
    }

    @Override
    public Optional<String> consume(String key) {
        return Optional.ofNullable(redis.opsForValue().getAndDelete(redisKey(key)));
    }

    @Override
    public Optional<String> peek(String key) {
        return Optional.ofNullable(redis.opsForValue().get(redisKey(key)));
    }

    @Override
    public void remove(String key) {
        redis.delete(redisKey(key));
    }

    @Override
    public long getCounter(String key) {
        String v = redis.opsForValue().get(redisKey(key));
        if (v == null) {
            return 0L;
        }
        try {
            return Long.parseLong(v);
        } catch (NumberFormatException notACounter) {
            return 0L;
        }
    }

    @Override
    public Optional<Duration> remainingTtl(String key) {
        Long ms = redis.getExpire(redisKey(key), java.util.concurrent.TimeUnit.MILLISECONDS);
        return ms == null || ms <= 0 ? Optional.empty() : Optional.of(Duration.ofMillis(ms));
    }

    @Override
    public void removeIfEquals(String key, String expectedValue) {
        redis.execute(DELETE_IF_EQUALS_SCRIPT, List.of(redisKey(key)), expectedValue);
    }

    @Override
    public long increment(String key, Duration ttl) {
        Long value = redis.execute(INCREMENT_SCRIPT, List.of(redisKey(key)), String.valueOf(ttl.toMillis()));
        if (value == null) {
            throw new IllegalStateException("Redis returned no counter value");
        }
        return value;
    }
}
