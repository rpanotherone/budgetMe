package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.spenticals.common.exception.SessionStoreUnavailableException;
import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.connection.RedisStandaloneConfiguration;
import org.springframework.data.redis.connection.lettuce.LettuceConnectionFactory;
import org.springframework.data.redis.core.StringRedisTemplate;

/**
 * Runs the REAL Lua scripts of the Redis stores against a real Redis (the fake template only text-matches script
 * commands, so it cannot catch a flipped comparison or a wrong command order).
 *
 * <p>Redis URL: env {@code SPENTICALS_TEST_REDIS_URL} (default {@code redis://localhost:6379}; optional
 * {@code redis://:password@host:port}). Skipped when unreachable; with {@code SPENTICALS_TEST_REQUIRE_REDIS=true} (or
 * {@code -Dspenticals.test.requireRedis=true}) an unreachable Redis is a hard failure (mirrors
 * {@code SPENTICALS_TEST_REQUIRE_PG}).
 *
 * <p>Isolation: every key created here is either a random test key under {@code spenticals-test:<runId>:} or a store key
 * derived from a random token / user id; only keys this class created are deleted afterwards. It never issues
 * FLUSHDB/FLUSHALL and never touches other keys.
 */
class RedisScriptsRealRedisTest {

    private static final String RUN = "spenticals-test:" + UUID.randomUUID() + ":";
    private static LettuceConnectionFactory factory;
    private static StringRedisTemplate redis;
    private final List<String> created = new ArrayList<>();

    @BeforeAll
    static void connect() {
        String url = env("SPENTICALS_TEST_REDIS_URL", "redis://localhost:6379");
        URI uri = URI.create(url);
        RedisStandaloneConfiguration cfg = new RedisStandaloneConfiguration(
                uri.getHost() == null ? "localhost" : uri.getHost(), uri.getPort() < 0 ? 6379 : uri.getPort());
        if (uri.getUserInfo() != null) {
            String pw = uri.getUserInfo().contains(":")
                    ? uri.getUserInfo().substring(uri.getUserInfo().indexOf(':') + 1)
                    : uri.getUserInfo();
            cfg.setPassword(pw);
        }
        LettuceConnectionFactory f = new LettuceConnectionFactory(cfg);
        f.afterPropertiesSet();
        StringRedisTemplate t = new StringRedisTemplate(f);
        t.afterPropertiesSet();
        try {
            assertThat(t.execute((org.springframework.data.redis.core.RedisCallback<String>) c -> c.ping()))
                    .isEqualTo("PONG");
            factory = f;
            redis = t;
        } catch (RuntimeException | AssertionError unreachable) {
            f.destroy();
            if ("true".equalsIgnoreCase(env("SPENTICALS_TEST_REQUIRE_REDIS",
                    System.getProperty("spenticals.test.requireRedis", "false")))) {
                throw new IllegalStateException(
                        "SPENTICALS_TEST_REQUIRE_REDIS=true but Redis is unreachable at " + url, unreachable);
            }
        }
        assumeTrue(redis != null, "No reachable Redis at " + url + " - skipping real-Redis script tests");
    }

    @AfterAll
    static void close() {
        if (factory != null) {
            factory.destroy();
        }
    }

    @AfterEach
    void cleanUp() {
        // only the keys this test created
        if (!created.isEmpty()) {
            redis.delete(created);
            created.clear();
        }
    }

    private static String env(String k, String d) {
        String v = System.getenv(k);
        return v == null || v.isBlank() ? d : v;
    }

    private String key(String name) {
        String k = RUN + UUID.randomUUID() + ":" + name;
        created.add(k);
        return k;
    }

    private long pttl(String k) {
        Long v = redis.getExpire(k, java.util.concurrent.TimeUnit.MILLISECONDS);
        return v == null ? -99 : v;
    }

    // ---- refresh CREATE script ------------------------------------------------------------------------------

    @Test
    void createSetsTokenIndexMemberAndIndexTtl() {
        String token = key("tok");
        String index = key("idx");
        Long r = redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(token, index), "9999999999|u", "60000", "h1");
        assertThat(r).isEqualTo(1L);
        assertThat(redis.opsForValue().get(token)).isEqualTo("9999999999|u");
        assertThat(pttl(token)).isBetween(50_000L, 60_000L);
        assertThat(redis.opsForSet().members(index)).containsExactly("h1");
        assertThat(pttl(index)).as("a fresh index gets a TTL").isBetween(50_000L, 60_000L);
    }

    @Test
    void indexTtlIsTheMaximumOfExistingAndNewInBothDirections() {
        String index = key("idx");
        // short -> long: TTL grows to the long one
        redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(key("t1"), index), "v", "20000", "a");
        assertThat(pttl(index)).isBetween(10_000L, 20_000L);
        redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(key("t2"), index), "v", "200000", "b");
        assertThat(pttl(index)).as("longer session extends the index").isBetween(190_000L, 200_000L);
        // long -> short: TTL must NOT shrink
        redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(key("t3"), index), "v", "30000", "c");
        assertThat(pttl(index)).as("shorter session never shrinks the index").isGreaterThan(150_000L);
        assertThat(redis.opsForSet().members(index)).containsExactlyInAnyOrder("a", "b", "c");
    }

    // ---- refresh REVOKE-ALL script ---------------------------------------------------------------------------

    @Test
    void revokeAllDeletesTheUsersTokensAndIndexOnlyAndNoopsOnMissingIndex() {
        String prefix = RUN + UUID.randomUUID() + ":refresh:";
        String indexA = key("idxA");
        String indexB = key("idxB");
        for (String h : new String[] {"a1", "a2"}) {
            created.add(prefix + h);
            redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(prefix + h, indexA), "v", "60000", h);
        }
        created.add(prefix + "b1");
        redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(prefix + "b1", indexB), "v", "60000", "b1");

        Long n = redis.execute(RedisRefreshTokenStore.REVOKE_ALL_SCRIPT, List.of(indexA), prefix);
        assertThat(n).isEqualTo(2L);
        assertThat(redis.hasKey(prefix + "a1")).isFalse();
        assertThat(redis.hasKey(prefix + "a2")).isFalse();
        assertThat(redis.hasKey(indexA)).isFalse();
        assertThat(redis.hasKey(prefix + "b1")).as("other user untouched").isTrue();
        assertThat(redis.opsForSet().members(indexB)).containsExactly("b1");

        assertThat(redis.execute(RedisRefreshTokenStore.REVOKE_ALL_SCRIPT, List.of(key("none")), prefix))
                .isEqualTo(0L);
        assertThat(redis.hasKey(prefix + "b1")).isTrue();
    }

    // ---- BE-024: wrong-type index key fails cleanly BEFORE any write ----------------------------------------

    @Test
    void createWithWrongTypeIndexFailsBeforeAnyWrite() {
        String token = key("tok");
        String index = key("idx");
        redis.opsForValue().set(index, "i-am-a-string");
        Long r = redis.execute(RedisRefreshTokenStore.CREATE_SCRIPT, List.of(token, index), "v", "60000", "h");
        assertThat(r).isEqualTo(RedisRefreshTokenStore.WRONG_TYPE);
        assertThat(redis.hasKey(token)).as("no orphan token key").isFalse();
        assertThat(redis.opsForValue().get(index)).isEqualTo("i-am-a-string");
    }

    @Test
    void revokeAllWithWrongTypeIndexFailsBeforeDeletingAnything() {
        String prefix = RUN + UUID.randomUUID() + ":refresh:";
        created.add(prefix + "x");
        redis.opsForValue().set(prefix + "x", "v");
        String index = key("idx");
        redis.opsForValue().set(index, "string");
        Long r = redis.execute(RedisRefreshTokenStore.REVOKE_ALL_SCRIPT, List.of(index), prefix);
        assertThat(r).isEqualTo(RedisRefreshTokenStore.WRONG_TYPE);
        assertThat(redis.hasKey(index)).isTrue();
        assertThat(redis.hasKey(prefix + "x")).isTrue();
    }

    @Test
    void storeLevelWrongTypeIndexRaisesCleanErrorAndLeavesNoPartialState() {
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        UUID user = UUID.randomUUID();
        String index = RedisRefreshTokenStore.userIndexKey(user);
        created.add(index);
        redis.opsForValue().set(index, "corrupt");
        assertThatThrownBy(() -> store.create(user, Instant.now().plusSeconds(60)))
                .isInstanceOf(SessionStoreUnavailableException.class).hasMessageContaining("unexpected type");
        assertThatThrownBy(() -> store.revokeAllForUser(user)).isInstanceOf(SessionStoreUnavailableException.class);
        assertThat(redis.opsForValue().get(index)).isEqualTo("corrupt");
    }

    @Test
    void storeLevelRoundTripAgainstRealRedis() {
        RedisRefreshTokenStore store = new RedisRefreshTokenStore(redis);
        UUID user = UUID.randomUUID();
        created.add(RedisRefreshTokenStore.userIndexKey(user));
        String t1 = store.create(user, Instant.now().plus(Duration.ofMinutes(5)));
        String t2 = store.create(user, Instant.now().plus(Duration.ofMinutes(10)));
        created.add(RedisRefreshTokenStore.redisKey(t1));
        created.add(RedisRefreshTokenStore.redisKey(t2));
        assertThat(store.consume(t1)).get().extracting(RefreshTokenSession::userId).isEqualTo(user);
        assertThat(store.consume(t1)).isEmpty();
        store.revokeAllForUser(user);
        assertThat(store.consume(t2)).isEmpty();
        assertThat(redis.hasKey(RedisRefreshTokenStore.userIndexKey(user))).isFalse();
    }

    // ---- OTP attempts counter script + compare-and-delete script ---------------------------------------------

    @Test
    void attemptsCounterIncrementsAndSetsTtlOnlyOnCreation() {
        String k = key("attempts");
        assertThat(redis.execute(RedisVerificationCodeStore.INCREMENT_SCRIPT, List.of(k), "100000")).isEqualTo(1L);
        assertThat(pttl(k)).isBetween(90_000L, 100_000L);
        // later calls with another TTL must neither extend nor shorten it
        assertThat(redis.execute(RedisVerificationCodeStore.INCREMENT_SCRIPT, List.of(k), "5000")).isEqualTo(2L);
        assertThat(redis.execute(RedisVerificationCodeStore.INCREMENT_SCRIPT, List.of(k), "900000")).isEqualTo(3L);
        assertThat(pttl(k)).isBetween(80_000L, 100_000L);
    }

    @Test
    void compareAndDeleteDeletesOnlyOnMatch() {
        String k = key("otp");
        redis.opsForValue().set(k, "new-digest");
        assertThat(redis.execute(RedisVerificationCodeStore.DELETE_IF_EQUALS_SCRIPT, List.of(k), "old-digest"))
                .isEqualTo(0L);
        assertThat(redis.opsForValue().get(k)).isEqualTo("new-digest");
        assertThat(redis.execute(RedisVerificationCodeStore.DELETE_IF_EQUALS_SCRIPT, List.of(k), "new-digest"))
                .isEqualTo(1L);
        assertThat(redis.hasKey(k)).isFalse();
        assertThat(redis.execute(RedisVerificationCodeStore.DELETE_IF_EQUALS_SCRIPT, List.of(key("missing")), "x"))
                .isEqualTo(0L);
    }

    // ---- BE-029 (real Lua/TTL) ----

    @Test
    void cooldownCounterWindowIsFixedAndRemainingTtlIsReported() throws Exception {
        RedisVerificationCodeStore store = new RedisVerificationCodeStore(redis);
        String logical = "otp-cd:" + UUID.randomUUID() + "@example.com";
        created.add(RedisVerificationCodeStore.redisKey(logical));
        assertThat(store.increment(logical, Duration.ofSeconds(2))).isEqualTo(1L);
        assertThat(store.remainingTtl(logical).orElseThrow().toMillis()).isBetween(1L, 2000L);
        Thread.sleep(700);
        assertThat(store.increment(logical, Duration.ofSeconds(2))).as("blocked attempt").isEqualTo(2L);
        Thread.sleep(1500); // 2.2 s after the first one: the blocked attempt did not extend the window
        assertThat(store.remainingTtl(logical)).isEmpty();
        assertThat(store.increment(logical, Duration.ofSeconds(2))).as("allowed again").isEqualTo(1L);
    }

    // ---- BE-024 end to end on real stores: corrupted index -> 503 outcomes, nothing stray, token restored ----

    @Test
    void corruptedIndexGives503OutcomesWithoutStrayKeysAndResetTokenSurvives() {
        RedisVerificationCodeStore codes = new RedisVerificationCodeStore(redis);
        RedisRefreshTokenStore sessions = new RedisRefreshTokenStore(redis);
        UUID userId = UUID.randomUUID();
        String index = RedisRefreshTokenStore.userIndexKey(userId);
        created.add(index);

        org.springframework.security.crypto.password.PasswordEncoder enc =
                org.mockito.Mockito.mock(org.springframework.security.crypto.password.PasswordEncoder.class);
        org.mockito.Mockito.when(enc.encode(org.mockito.ArgumentMatchers.any())).thenReturn("enc");
        com.spenticals.users.repository.UserRepository users =
                org.mockito.Mockito.mock(com.spenticals.users.repository.UserRepository.class);
        com.spenticals.users.entity.User u = new com.spenticals.users.entity.User();
        u.setId(userId);
        u.setEmail("real-redis@example.com");
        u.setStatus(com.spenticals.common.enums.UserStatus.ACTIVE);
        org.mockito.Mockito.when(users.findByEmailIgnoreCase("real-redis@example.com"))
                .thenReturn(java.util.Optional.of(u));
        org.mockito.Mockito.when(users.findById(userId)).thenReturn(java.util.Optional.of(u));
        com.spenticals.config.properties.SpenticalsProperties props = new com.spenticals.config.properties.SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        props.getSecurity().setOtpResendCooldownSeconds(0);
        AuthServiceImpl service = new AuthServiceImpl(users, enc, org.mockito.Mockito.mock(
                com.spenticals.auth.security.JwtService.class), sessions, codes, props, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));

        // a healthy session first, then corrupt the index ("SET idxKey x" where a set is expected)
        String healthy = sessions.create(userId, Instant.now().plusSeconds(300));
        created.add(RedisRefreshTokenStore.redisKey(healthy));
        String resetToken = service.forgotPassword(
                new com.spenticals.auth.dto.ForgotPasswordRequest("real-redis@example.com")).devResetToken();
        created.add(RedisVerificationCodeStore.redisKey("reset:" + resetToken));
        redis.delete(index);
        redis.opsForValue().set(index, "x");

        // refresh issue -> 503-type error and NO stray token key
        long keysBefore = countKeys();
        assertThatThrownBy(() -> sessions.create(userId, Instant.now().plusSeconds(300)))
                .isInstanceOf(SessionStoreUnavailableException.class);
        assertThat(countKeys()).as("no stray token key").isEqualTo(keysBefore);
        // logout of the healthy session -> 503-type error (token already deleted, retry is a no-op)
        assertThatThrownBy(() -> sessions.revoke(healthy)).isInstanceOf(SessionStoreUnavailableException.class);
        sessions.revoke(healthy);
        // reset -> 503-type error, the password change is not applied by the failed attempt and the token is restored
        assertThatThrownBy(() -> service.resetPassword(
                new com.spenticals.auth.dto.ResetPasswordRequest(resetToken, "newPass123")))
                .isInstanceOf(SessionStoreUnavailableException.class);
        assertThat(codes.remainingTtl("reset:" + resetToken)).as("token restored with a TTL").isPresent();
        // repair the index: the SAME reset token now works, exactly once
        redis.delete(index);
        assertThat(service.resetPassword(
                new com.spenticals.auth.dto.ResetPasswordRequest(resetToken, "newPass123")).accepted()).isTrue();
        assertThatThrownBy(() -> service.resetPassword(
                new com.spenticals.auth.dto.ResetPasswordRequest(resetToken, "newPass123")))
                .isInstanceOf(com.spenticals.common.exception.BadRequestException.class);
    }

    private long countKeys() {
        return redis.keys("spenticals:refresh:*").size();
    }

    @Test
    void loginThrottleCountersWorkOnRealRedisAndExpireWithTheWindow() throws Exception {
        RedisVerificationCodeStore store = new RedisVerificationCodeStore(redis);
        com.spenticals.config.properties.SpenticalsProperties p = new com.spenticals.config.properties.SpenticalsProperties();
        p.getSecurity().getLoginThrottle().setMaxFailuresPerIdentifierIp(2);
        String id = "throttle-" + UUID.randomUUID() + "@example.com";
        for (String k : new String[] {"login-fail:pair|" + id + "|1.1.1.1", "login-fail:id|" + id, "login-fail:ip|1.1.1.1"}) {
            created.add(RedisVerificationCodeStore.redisKey(k));
        }
        LoginThrottle throttle = new LoginThrottle(store, p, Duration.ofSeconds(1));
        throttle.begin(id, "1.1.1.1");
        throttle.recordFailure(id, "1.1.1.1");
        throttle.begin(id, "1.1.1.1");
        assertThatThrownBy(() -> throttle.begin(id, "1.1.1.1"))
                .isInstanceOf(com.spenticals.common.exception.TooManyRequestsException.class);
        assertThat(store.getCounter("login-fail:id|" + id)).isEqualTo(1L);
        Thread.sleep(1300);
        throttle.begin(id, "1.1.1.1");
        assertThat(store.getCounter("login-fail:id|" + id)).isZero();
    }
}
