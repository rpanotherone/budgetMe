package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.LoginRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.TooManyRequestsException;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.data.redis.RedisConnectionFailureException;
import org.springframework.security.crypto.password.PasswordEncoder;

/** BE-042: failed-login lockout (identifier+IP 10, identifier 50, IP 100 per 15 min by default). */
class LoginThrottleTest {

    private static final String EMAIL = "user@example.com";
    private static final String GOOD = "good-password";

    private final AtomicInteger passwordChecks = new AtomicInteger();
    private final FakeStringRedisTemplate fake = new FakeStringRedisTemplate();

    private VerificationCodeStore store(String backend) {
        return "memory".equals(backend) ? new InMemoryVerificationCodeStore()
                : new RedisVerificationCodeStore(new FakeStringRedisTemplate());
    }

    private AuthServiceImpl service(VerificationCodeStore store, SpenticalsProperties props, UserStatus status) {
        UserRepository users = mock(UserRepository.class);
        User u = new User();
        u.setId(UUID.randomUUID());
        u.setEmail(EMAIL);
        u.setStatus(status);
        u.setPasswordHash("hash");
        when(users.findByEmailIgnoreCase(EMAIL)).thenReturn(Optional.of(u));
        when(users.findByEmailIgnoreCase("nobody@example.com")).thenReturn(Optional.empty());
        for (int i = 0; i < 200; i++) {
            when(users.findByEmailIgnoreCase("spray" + i + "@example.com")).thenReturn(Optional.empty());
        }
        JwtService jwt = mock(JwtService.class);
        when(jwt.createAccessToken(any())).thenReturn("jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(60));
        PasswordEncoder enc = mock(PasswordEncoder.class);
        when(enc.matches(any(), any())).thenAnswer(i -> {
            passwordChecks.incrementAndGet();
            return GOOD.equals(i.getArgument(0));
        });
        return new AuthServiceImpl(users, enc, jwt, new InMemoryRefreshTokenStore(), store, props, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));
    }

    private static SpenticalsProperties props() {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().setOtpResendCooldownSeconds(0);
        return p;
    }

    private static void fail(AuthServiceImpl s, String user, String ip) {
        assertThatThrownBy(() -> s.login(new LoginRequest(user, "wrong"), ip)).isInstanceOf(UnauthorizedException.class)
                .hasMessage("Invalid username or password");
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void tenWrongThenEvenTheCorrectPasswordIs429WithRetryAfter(String backend) {
        AuthServiceImpl s = service(store(backend), props(), UserStatus.ACTIVE);
        for (int i = 0; i < 10; i++) {
            fail(s, EMAIL, "1.1.1.1");
        }
        assertThatThrownBy(() -> s.login(new LoginRequest(EMAIL, GOOD), "1.1.1.1"))
                .isInstanceOfSatisfying(TooManyRequestsException.class, e -> {
                    assertThat(e.getRetryAfterSeconds()).isBetween(1L, 900L);
                    assertThat(e.getMessage()).isEqualTo("Too many failed login attempts. Try again in 15 minutes.");
                });
        assertThat(passwordChecks.get()).as("the locked request never reached the password check").isEqualTo(10);
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void unknownAndInactiveUsersAreCountedAndLockedExactlyLikeKnownOnes(String backend) {
        String knownMessage;
        AuthServiceImpl known = service(store(backend), props(), UserStatus.ACTIVE);
        for (int i = 0; i < 10; i++) {
            fail(known, EMAIL, "1.1.1.1");
        }
        knownMessage = lockedMessage(known, EMAIL, "1.1.1.1");

        AuthServiceImpl unknownUser = service(store(backend), props(), UserStatus.ACTIVE);
        for (int i = 0; i < 10; i++) {
            fail(unknownUser, "nobody@example.com", "1.1.1.1");
        }
        assertThat(lockedMessage(unknownUser, "nobody@example.com", "1.1.1.1")).isEqualTo(knownMessage);

        AuthServiceImpl inactive = service(store(backend), props(), UserStatus.INACTIVE);
        for (int i = 0; i < 10; i++) {
            fail(inactive, EMAIL, "1.1.1.1");
        }
        assertThat(lockedMessage(inactive, EMAIL, "1.1.1.1")).isEqualTo(knownMessage);
    }

    private static String lockedMessage(AuthServiceImpl s, String user, String ip) {
        try {
            s.login(new LoginRequest(user, "wrong"), ip);
        } catch (TooManyRequestsException e) {
            return e.getMessage() + "|" + (e.getRetryAfterSeconds() > 0);
        }
        throw new AssertionError("expected a lockout");
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void successResetsOnlyThePairCounterAndOtherIpsAreNotLockedByIt(String backend) {
        AuthServiceImpl s = service(store(backend), props(), UserStatus.ACTIVE);
        for (int i = 0; i < 9; i++) {
            fail(s, EMAIL, "1.1.1.1");
        }
        assertThat(s.login(new LoginRequest(EMAIL, GOOD), "1.1.1.1").accessToken()).isEqualTo("jwt");
        for (int i = 0; i < 9; i++) { // pair counter was reset: nine more failures are still allowed
            fail(s, EMAIL, "1.1.1.1");
        }
        // 18 failures on the identifier counter survive the success (limit 50)
        for (int i = 0; i < 10; i++) {
            fail(s, EMAIL, "2.2.2.2"); // another IP has its own pair counter
        }
        assertThatThrownBy(() -> s.login(new LoginRequest(EMAIL, GOOD), "2.2.2.2"))
                .isInstanceOf(TooManyRequestsException.class);
        assertThat(s.login(new LoginRequest(EMAIL, GOOD), "3.3.3.3").accessToken()).isEqualTo("jwt");
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void identifierLimitHoldsAcrossManyIpsAndIpLimitAcrossManyUsernames(String backend) {
        SpenticalsProperties p = props();
        p.getSecurity().getLoginThrottle().setMaxFailuresPerIdentifier(5);
        p.getSecurity().getLoginThrottle().setMaxFailuresPerIp(5);
        AuthServiceImpl s = service(store(backend), p, UserStatus.ACTIVE);
        for (int i = 0; i < 5; i++) {
            fail(s, EMAIL, "9.9.9." + i); // five distinct IPs, one account
        }
        assertThatThrownBy(() -> s.login(new LoginRequest(EMAIL, GOOD), "9.9.9.77"))
                .isInstanceOf(TooManyRequestsException.class);

        AuthServiceImpl spray = service(store(backend), p, UserStatus.ACTIVE);
        for (int i = 0; i < 5; i++) {
            fail(spray, "spray" + i + "@example.com", "8.8.8.8"); // one IP, five usernames
        }
        assertThatThrownBy(() -> spray.login(new LoginRequest("spray6@example.com", "x"), "8.8.8.8"))
                .isInstanceOf(TooManyRequestsException.class);
        assertThat(spray.login(new LoginRequest(EMAIL, GOOD), "7.7.7.7").accessToken()).isEqualTo("jwt");
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void thirtyConcurrentWrongLoginsEvaluateExactlyTheLimit(String backend) throws Exception {
        AuthServiceImpl s = service(store(backend), props(), UserStatus.ACTIVE);
        int n = 30;
        ExecutorService pool = Executors.newFixedThreadPool(n);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Integer>> fs = new ArrayList<>();
        for (int i = 0; i < n; i++) {
            fs.add(pool.submit(() -> {
                go.await();
                try {
                    s.login(new LoginRequest(EMAIL, "wrong"), "5.5.5.5");
                    return 200;
                } catch (UnauthorizedException e) {
                    return 401;
                } catch (TooManyRequestsException e) {
                    return 429;
                }
            }));
        }
        go.countDown();
        int c401 = 0;
        int c429 = 0;
        for (Future<Integer> f : fs) {
            int code = f.get(30, TimeUnit.SECONDS);
            c401 += code == 401 ? 1 : 0;
            c429 += code == 429 ? 1 : 0;
        }
        pool.shutdownNow();
        assertThat(c401).isEqualTo(10);
        assertThat(c429).isEqualTo(20);
        assertThat(passwordChecks.get()).isEqualTo(10);
    }

    @Test
    void redisHoldsNoRawUsernameOrIp() {
        AuthServiceImpl s = service(new RedisVerificationCodeStore(fake), props(), UserStatus.ACTIVE);
        fail(s, "victim.name@example.com", "203.0.113.9");
        assertThat(fake.data.keySet()).anyMatch(k -> k.startsWith("spenticals:vc:login-fail:"));
        assertThat(fake.data.keySet()).noneMatch(k -> k.contains("victim") || k.contains("203.0.113"));
    }

    @Test
    void disabledFlagMeansNoLockoutAndNoCounters() {
        SpenticalsProperties p = props();
        p.getSecurity().getLoginThrottle().setEnabled(false);
        AuthServiceImpl s = service(new RedisVerificationCodeStore(fake), p, UserStatus.ACTIVE);
        for (int i = 0; i < 150; i++) {
            fail(s, EMAIL, "1.1.1.1");
        }
        assertThat(s.login(new LoginRequest(EMAIL, GOOD), "1.1.1.1").accessToken()).isEqualTo("jwt");
        assertThat(fake.data).isEmpty();
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void theWindowEndsTheLock(String backend) throws Exception {
        SpenticalsProperties p = props();
        p.getSecurity().getLoginThrottle().setMaxFailuresPerIdentifierIp(2);
        LoginThrottle throttle = new LoginThrottle(store(backend), p, Duration.ofSeconds(1));
        throttle.begin(EMAIL, "1.1.1.1");
        throttle.recordFailure(EMAIL, "1.1.1.1");
        throttle.begin(EMAIL, "1.1.1.1");
        assertThatThrownBy(() -> throttle.begin(EMAIL, "1.1.1.1")).isInstanceOf(TooManyRequestsException.class);
        Thread.sleep(1200);
        throttle.begin(EMAIL, "1.1.1.1"); // new window
    }

    @Test
    void storeDownFailsClosedWithAStoreError() {
        VerificationCodeStore down = new InMemoryVerificationCodeStore() {
            @Override
            public long increment(String key, Duration ttl) {
                throw new RedisConnectionFailureException("down");
            }

            @Override
            public long getCounter(String key) {
                throw new RedisConnectionFailureException("down");
            }
        };
        AuthServiceImpl s = service(down, props(), UserStatus.ACTIVE);
        assertThatThrownBy(() -> s.login(new LoginRequest(EMAIL, GOOD), "1.1.1.1"))
                .isInstanceOf(RedisConnectionFailureException.class);
        assertThat(passwordChecks.get()).isZero();
    }

    @Test
    void otpCooldownAndLoginLockoutAreIndependent() {
        SpenticalsProperties p = props();
        p.getSecurity().setOtpResendCooldownSeconds(30);
        AuthServiceImpl s = service(new InMemoryVerificationCodeStore(), p, UserStatus.ACTIVE);
        for (int i = 0; i < 10; i++) {
            fail(s, EMAIL, "1.1.1.1");
        }
        assertThatThrownBy(() -> s.login(new LoginRequest(EMAIL, GOOD), "1.1.1.1"))
                .isInstanceOf(TooManyRequestsException.class);
        assertThat(s.sendOtp(new com.spenticals.auth.dto.OtpSendRequest(EMAIL)).destination()).isEqualTo(EMAIL);
    }
}
