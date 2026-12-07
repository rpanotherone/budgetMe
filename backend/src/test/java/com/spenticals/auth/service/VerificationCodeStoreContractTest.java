package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Behaviour every VerificationCodeStore must have; run against in-memory and (via a faithful fake) Redis. */
abstract class VerificationCodeStoreContractTest {

    VerificationCodeStore store;

    abstract VerificationCodeStore create();

    @BeforeEach
    void init() {
        store = create();
    }

    @Test
    void putThenPeekDoesNotConsume() {
        store.put("otp:a", "123456", Duration.ofMinutes(10));
        assertThat(store.peek("otp:a")).contains("123456");
        assertThat(store.peek("otp:a")).contains("123456");
    }

    @Test
    void consumeIsOneTime() {
        store.put("reset:t", "a@b.com", Duration.ofHours(1));
        assertThat(store.consume("reset:t")).contains("a@b.com");
        assertThat(store.consume("reset:t")).isEmpty();
        assertThat(store.peek("reset:t")).isEmpty();
    }

    @Test
    void missingKeysAreEmpty() {
        assertThat(store.peek("otp:none")).isEmpty();
        assertThat(store.consume("otp:none")).isEmpty();
        store.remove("otp:none");
    }

    @Test
    void removeDeletes() {
        store.put("otp:a", "1", Duration.ofMinutes(1));
        store.remove("otp:a");
        assertThat(store.peek("otp:a")).isEmpty();
    }

    @Test
    void putOverwrites() {
        store.put("otp:a", "1", Duration.ofMinutes(1));
        store.put("otp:a", "2", Duration.ofMinutes(1));
        assertThat(store.peek("otp:a")).contains("2");
    }

    @Test
    void kindsAndDestinationsAreIsolated() {
        store.put("otp:x", "1", Duration.ofMinutes(1));
        store.put("reset:x", "2", Duration.ofMinutes(1));
        store.put("otp-verified:x", "3", Duration.ofMinutes(1));
        store.put("otp:y", "4", Duration.ofMinutes(1));
        assertThat(store.peek("otp:x")).contains("1");
        assertThat(store.peek("reset:x")).contains("2");
        assertThat(store.peek("otp-verified:x")).contains("3");
        assertThat(store.peek("otp:y")).contains("4");
        store.remove("otp:x");
        assertThat(store.peek("reset:x")).contains("2");
    }

    @Test
    void emailAndPhoneStyleKeysWork() {
        store.put("otp:user+tag@example.com", "9", Duration.ofMinutes(1));
        store.put("otp:+919876543210", "8", Duration.ofMinutes(1));
        assertThat(store.peek("otp:user+tag@example.com")).contains("9");
        assertThat(store.peek("otp:+919876543210")).contains("8");
    }

    @Test
    void expiredEntriesDisappear() throws Exception {
        store.put("otp:a", "1", Duration.ofMillis(60));
        store.put("reset:a", "2", Duration.ofMillis(60));
        Thread.sleep(150);
        assertThat(store.peek("otp:a")).isEmpty();
        assertThat(store.consume("reset:a")).isEmpty();
    }

    @Test
    void zeroTtlStoresNothing() throws Exception {
        store.put("otp:a", "1", Duration.ZERO);
        Thread.sleep(5); // in-memory expiry is "strictly before now": visible within the same tick otherwise
        assertThat(store.peek("otp:a")).isEmpty();
    }

    @Test
    void incrementCountsFromOne() {
        assertThat(store.increment("otp-attempts:a", Duration.ofMinutes(1))).isEqualTo(1);
        assertThat(store.increment("otp-attempts:a", Duration.ofMinutes(1))).isEqualTo(2);
        assertThat(store.increment("otp-attempts:b", Duration.ofMinutes(1))).isEqualTo(1);
        store.remove("otp-attempts:a");
        assertThat(store.increment("otp-attempts:a", Duration.ofMinutes(1))).isEqualTo(1);
    }

    @Test
    void incrementWindowIsFixedAndRestartsAfterExpiry() throws Exception {
        assertThat(store.increment("c", Duration.ofMillis(300))).isEqualTo(1);
        Thread.sleep(150);
        assertThat(store.increment("c", Duration.ofMillis(300))).isEqualTo(2); // must NOT extend ttl
        Thread.sleep(200); // 350ms since creation > 300ms, only 200ms since last increment
        assertThat(store.increment("c", Duration.ofMillis(300))).isEqualTo(1);
    }

    @Test
    void incrementIsAtomicUnderConcurrency() throws Exception {
        var pool = Executors.newFixedThreadPool(16);
        var futures = new ArrayList<Future<Long>>();
        for (int i = 0; i < 400; i++) {
            futures.add(pool.submit(() -> store.increment("cc", Duration.ofMinutes(1))));
        }
        var seen = new HashSet<Long>();
        for (var f : futures) {
            seen.add(f.get());
        }
        pool.shutdown();
        assertThat(seen).hasSize(400).contains(1L, 400L);
    }
}

class InMemoryVerificationCodeStoreContractTest extends VerificationCodeStoreContractTest {
    @Override
    VerificationCodeStore create() {
        return new InMemoryVerificationCodeStore();
    }
}

class RedisFakeVerificationCodeStoreContractTest extends VerificationCodeStoreContractTest {
    @Override
    VerificationCodeStore create() {
        return new RedisVerificationCodeStore(new FakeStringRedisTemplate());
    }
}
