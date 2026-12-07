package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

/** Behaviour every RefreshTokenStore must have; run against in-memory and (via a faithful fake) Redis. */
abstract class RefreshTokenStoreContractTest {

    RefreshTokenStore store;

    abstract RefreshTokenStore create();

    @BeforeEach
    void init() {
        store = create();
    }

    private static Instant in(Duration d) {
        return Instant.now().plus(d);
    }

    @Test
    void consumeReturnsSessionOnceThenEmpty() {
        UUID id = UUID.randomUUID();
        Instant exp = in(Duration.ofDays(1));
        String t = store.create(id, exp);
        var s = store.consume(t).orElseThrow();
        assertThat(s.userId()).isEqualTo(id);
        assertThat(s.expiresAt().getEpochSecond()).isEqualTo(exp.getEpochSecond());
        assertThat(store.consume(t)).isEmpty(); // rotation: old token rejected
    }

    @Test
    void tokensAreUniqueAndLongEnough() {
        var seen = new HashSet<String>();
        for (int i = 0; i < 200; i++) {
            String t = store.create(UUID.randomUUID(), in(Duration.ofDays(1)));
            assertThat(t).hasSizeGreaterThanOrEqualTo(64).matches("[A-Za-z0-9_-]+");
            assertThat(seen.add(t)).isTrue();
        }
    }

    @Test
    void revokeInvalidatesAndIsIdempotent() {
        String t = store.create(UUID.randomUUID(), in(Duration.ofDays(1)));
        store.revoke(t);
        store.revoke(t);
        assertThat(store.consume(t)).isEmpty();
    }

    @Test
    void revokeOneLeavesOthers() {
        String t1 = store.create(UUID.randomUUID(), in(Duration.ofDays(1)));
        String t2 = store.create(UUID.randomUUID(), in(Duration.ofDays(1)));
        store.revoke(t1);
        assertThat(store.consume(t2)).isPresent();
    }

    @Test
    void unknownTokenIsEmpty() {
        assertThat(store.consume("nope")).isEmpty();
        store.revoke("nope");
    }

    @Test
    void alreadyExpiredSessionIsNeverUsable() {
        String t = store.create(UUID.randomUUID(), Instant.now().minusSeconds(10));
        assertThat(store.consume(t)).isEmpty();
    }

    @Test
    void sessionExpiresAfterTtl() throws Exception {
        String t = store.create(UUID.randomUUID(), Instant.now().plusMillis(1200));
        Thread.sleep(2300);
        assertThat(store.consume(t)).isEmpty();
    }

    @Test
    void concurrentConsumeYieldsExactlyOneWinner() throws Exception {
        String t = store.create(UUID.randomUUID(), in(Duration.ofDays(1)));
        var pool = Executors.newFixedThreadPool(16);
        var fs = new ArrayList<Future<Boolean>>();
        for (int i = 0; i < 64; i++) {
            fs.add(pool.submit(() -> store.consume(t).isPresent()));
        }
        int wins = 0;
        for (var f : fs) {
            wins += f.get() ? 1 : 0;
        }
        pool.shutdown();
        assertThat(wins).isEqualTo(1);
    }

    @Test
    void revokeAllForUserEndsOnlyThatUsersSessions() {
        UUID alice = UUID.randomUUID();
        UUID bob = UUID.randomUUID();
        String a1 = store.create(alice, in(Duration.ofDays(1)));
        String a2 = store.create(alice, in(Duration.ofDays(1)));
        String b1 = store.create(bob, in(Duration.ofDays(1)));
        String consumedBefore = store.create(alice, in(Duration.ofDays(1)));
        assertThat(store.consume(consumedBefore)).isPresent();

        store.revokeAllForUser(alice);

        assertThat(store.consume(a1)).isEmpty();
        assertThat(store.consume(a2)).isEmpty();
        assertThat(store.consume(b1)).isPresent();
        // sessions created after the revoke work again (new login after a reset)
        String a3 = store.create(alice, in(Duration.ofDays(1)));
        assertThat(store.consume(a3)).isPresent();
        store.revokeAllForUser(UUID.randomUUID()); // unknown user: no-op
    }

    @Test
    void revokedAndRotatedTokensLeaveNoStaleIndexEntryThatBreaksLaterRevokeAll() {
        UUID u = UUID.randomUUID();
        String t1 = store.create(u, in(Duration.ofDays(1)));
        store.revoke(t1);
        String t2 = store.create(u, in(Duration.ofDays(1)));
        store.revokeAllForUser(u);
        assertThat(store.consume(t2)).isEmpty();
        assertThat(store.consume(t1)).isEmpty();
    }
}

class InMemoryRefreshTokenStoreContractTest extends RefreshTokenStoreContractTest {
    @Override
    RefreshTokenStore create() {
        return new InMemoryRefreshTokenStore();
    }
}

class RedisFakeRefreshTokenStoreContractTest extends RefreshTokenStoreContractTest {
    @Override
    RefreshTokenStore create() {
        return new RedisRefreshTokenStore(new FakeStringRedisTemplate());
    }
}
