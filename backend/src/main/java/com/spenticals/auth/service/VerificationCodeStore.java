package com.spenticals.auth.service;

import java.time.Duration;
import java.util.Optional;

public interface VerificationCodeStore {

    void put(String key, String value, Duration ttl);

    Optional<String> consume(String key);

    Optional<String> peek(String key);

    void remove(String key);

    /** Atomically deletes {@code key} only if its current value equals {@code expectedValue}. */
    void removeIfEquals(String key, String expectedValue);

    /** Time left before {@code key} expires, or empty if it does not exist or has no expiry. */
    java.util.Optional<Duration> remainingTtl(String key);

    /** Current value of a counter created by {@link #increment}, 0 when absent or expired. */
    long getCounter(String key);

    /**
     * Atomically increments the counter at {@code key} and returns the new value. The TTL is applied only when the
     * counter is created (fixed window), so repeated increments never extend its life.
     */
    long increment(String key, Duration ttl);
}
