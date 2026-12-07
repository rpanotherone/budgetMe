package com.spenticals.auth.service;

import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "spenticals.stores.type", havingValue = "memory")
public class InMemoryVerificationCodeStore implements VerificationCodeStore {

    private final ConcurrentMap<String, Entry> entries = new ConcurrentHashMap<>();

    @Override
    public void put(String key, String value, Duration ttl) {
        entries.put(key, new Entry(value, Instant.now().plus(ttl)));
    }

    @Override
    public Optional<String> consume(String key) {
        Entry entry = entries.remove(key);
        if (entry == null || entry.expiresAt().isBefore(Instant.now())) {
            return Optional.empty();
        }
        return Optional.of(entry.value());
    }

    @Override
    public Optional<String> peek(String key) {
        Entry entry = entries.get(key);
        if (entry == null || entry.expiresAt().isBefore(Instant.now())) {
            entries.remove(key);
            return Optional.empty();
        }
        return Optional.of(entry.value());
    }

    @Override
    public void remove(String key) {
        entries.remove(key);
    }

    @Override
    public long getCounter(String key) {
        Entry e = entries.get(key);
        if (e == null || e.expiresAt().isBefore(Instant.now())) {
            return 0L;
        }
        try {
            return Long.parseLong(e.value());
        } catch (NumberFormatException notACounter) {
            return 0L;
        }
    }

    @Override
    public Optional<Duration> remainingTtl(String key) {
        Entry e = entries.get(key);
        if (e == null) {
            return Optional.empty();
        }
        Duration left = Duration.between(Instant.now(), e.expiresAt());
        return left.isNegative() || left.isZero() ? Optional.empty() : Optional.of(left);
    }

    @Override
    public void removeIfEquals(String key, String expectedValue) {
        entries.computeIfPresent(key, (k, e) -> e.value().equals(expectedValue) ? null : e);
    }

    @Override
    public long increment(String key, Duration ttl) {
        Instant now = Instant.now();
        Entry updated = entries.compute(key, (k, current) -> {
            if (current == null || current.expiresAt().isBefore(now)) {
                return new Entry("1", now.plus(ttl));
            }
            return new Entry(String.valueOf(Long.parseLong(current.value()) + 1), current.expiresAt());
        });
        return Long.parseLong(updated.value());
    }

    private record Entry(String value, Instant expiresAt) {
    }
}
