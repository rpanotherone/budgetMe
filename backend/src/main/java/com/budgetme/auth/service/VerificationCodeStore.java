package com.budgetme.auth.service;

import java.time.Duration;
import java.util.Optional;

public interface VerificationCodeStore {

    void put(String key, String value, Duration ttl);

    Optional<String> consume(String key);

    Optional<String> peek(String key);

    void remove(String key);

    /** Atomically deletes {@code key} only if its current value equals {@code expectedValue}. */
    void removeIfEquals(String key, String expectedValue);

    /**
     * Atomically increments the counter at {@code key} and returns the new value. The TTL is applied only when the
     * counter is created (fixed window), so repeated increments never extend its life.
     */
    long increment(String key, Duration ttl);
}
