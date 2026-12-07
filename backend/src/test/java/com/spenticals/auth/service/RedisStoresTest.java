package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.data.redis.core.script.RedisScript;

class RedisStoresTest {

    private StringRedisTemplate redis;
    private ValueOperations<String, String> ops;

    @SuppressWarnings("unchecked")
    @BeforeEach
    void setUp() {
        redis = mock(StringRedisTemplate.class);
        ops = mock(ValueOperations.class);
        when(redis.opsForValue()).thenReturn(ops);
        when(redis.opsForSet()).thenReturn(mock(org.springframework.data.redis.core.SetOperations.class));
    }

    @Test
    void codeKeysAreNamespacedHashedAndKeepType() {
        assertThat(RedisVerificationCodeStore.redisKey("reset:secret-token"))
                .startsWith("spenticals:vc:reset:").doesNotContain("secret-token");
        assertThat(RedisVerificationCodeStore.redisKey("otp:a@b.com")).doesNotContain("a@b.com");
    }

    @Test
    void putUsesTtlAndConsumeIsGetDelete() {
        RedisVerificationCodeStore store = new RedisVerificationCodeStore(redis);
        String k = RedisVerificationCodeStore.redisKey("otp:x");
        store.put("otp:x", "123456", Duration.ofMinutes(10));
        verify(ops).set(k, "123456", Duration.ofMinutes(10));
        when(ops.getAndDelete(k)).thenReturn("123456");
        assertThat(store.consume("otp:x")).contains("123456");
        when(ops.getAndDelete(k)).thenReturn(null);
        assertThat(store.consume("otp:x")).isEmpty();
    }

    @Test
    void peekAndRemove() {
        RedisVerificationCodeStore store = new RedisVerificationCodeStore(redis);
        String k = RedisVerificationCodeStore.redisKey("otp:x");
        when(ops.get(k)).thenReturn("1");
        assertThat(store.peek("otp:x")).contains("1");
        store.remove("otp:x");
        verify(redis).delete(k);
    }

    @Test
    @SuppressWarnings("unchecked")
    void incrementRunsAtomicScriptWithTtlMillis() {
        RedisVerificationCodeStore store = new RedisVerificationCodeStore(redis);
        when(redis.execute(any(RedisScript.class), anyList(), eq("600000"))).thenReturn(3L);
        assertThat(store.increment("otp-attempts:x", Duration.ofMinutes(10))).isEqualTo(3L);
    }

    @Test
    void inMemoryIncrementIsAtomicUnderConcurrency() throws Exception {
        InMemoryVerificationCodeStore store = new InMemoryVerificationCodeStore();
        var pool = Executors.newFixedThreadPool(8);
        var futures = new ArrayList<Future<?>>();
        for (int i = 0; i < 200; i++) {
            futures.add(pool.submit(() -> store.increment("c", Duration.ofMinutes(1))));
        }
        for (var f : futures) {
            f.get();
        }
        pool.shutdown();
        assertThat(store.peek("c")).contains("200");
    }

    @Test
    void refreshStoresHashedKeyAndRotatesOnce() {
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        UUID id = UUID.randomUUID();
        Instant exp = Instant.now().plus(Duration.ofDays(1));
        String token = store.create(id, exp);
        String k = RedisRefreshTokenStore.redisKey(token);
        assertThat(k).doesNotContain(token);
        String value = exp.getEpochSecond() + "|" + id;

        when(ops.getAndDelete(k)).thenReturn(value);
        assertThat(store.consume(token)).contains(
                new RefreshTokenSession(id, Instant.ofEpochSecond(exp.getEpochSecond())));
        when(ops.getAndDelete(k)).thenReturn(null);
        assertThat(store.consume(token)).isEmpty();
        store.revoke(token);
        verify(ops, org.mockito.Mockito.atLeast(2)).getAndDelete(k); // revoke = GETDEL (keeps the per-user index clean)
    }

    @Test
    void refreshExpiredSessionIsRejectedAndNotStored() {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(fake);
        String token = store.create(UUID.randomUUID(), Instant.now().minusSeconds(5));
        assertThat(fake.data).isEmpty();
        assertThat(fake.sets).isEmpty();
        fake.opsForValue().set(RedisRefreshTokenStore.redisKey(token),
                (Instant.now().getEpochSecond() - 5) + "|" + UUID.randomUUID(), Duration.ofMinutes(1));
        assertThat(store.consume(token)).isEmpty();
    }

    @Test
    void refreshRoundTripsAndCorruptOrLegacyValuesFailClosed() {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(fake);
        UUID id = UUID.randomUUID();
        String t = store.create(id, Instant.now().plusSeconds(600));
        assertThat(fake.data.get(RedisRefreshTokenStore.redisKey(t)).value()).doesNotContain("@");
        assertThat(store.consume(t).orElseThrow().userId()).isEqualTo(id);
        // includes the legacy "epoch|userId|email" format written by older builds
        for (String bad : new String[] {"garbage", "abc|" + id, "9999999999|not-a-uuid", "", "1|2",
                "9999999999|" + id + "|e@x.com", "9999999999|" + id + "|"}) {
            String t2 = "tok" + bad.hashCode();
            fake.opsForValue().set(RedisRefreshTokenStore.redisKey(t2), bad, Duration.ofMinutes(1));
            assertThat(store.consume(t2)).as(bad).isEmpty();
        }
    }
}
