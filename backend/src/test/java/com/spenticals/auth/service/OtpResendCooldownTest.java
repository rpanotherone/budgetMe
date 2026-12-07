package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.auth.dto.OtpSendRequest;
import com.spenticals.auth.dto.OtpVerifyRequest;
import com.spenticals.auth.dto.ResetPasswordRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.SessionStoreUnavailableException;
import com.spenticals.common.exception.TooManyRequestsException;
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
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.data.redis.RedisConnectionFailureException;
import org.springframework.security.crypto.password.PasswordEncoder;

/** BE-029 (OTP resend cooldown) and BE-024 (reset token restored when the session store fails). */
class OtpResendCooldownTest {

    private static final String EMAIL = "user@example.com";
    private static final UUID USER_ID = UUID.fromString("11111111-2222-3333-4444-555555555555");

    private static VerificationCodeStore backend(String name, FakeStringRedisTemplate fake) {
        return "memory".equals(name) ? new InMemoryVerificationCodeStore() : new RedisVerificationCodeStore(fake);
    }

    private static SpenticalsProperties props(int cooldown) {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().setExposeDevCodes(true);
        p.getSecurity().setOtpResendCooldownSeconds(cooldown);
        p.getSecurity().setOtpPhoneEnabled(true);
        return p;
    }

    private static AuthServiceImpl service(VerificationCodeStore codes, RefreshTokenStore refresh, SpenticalsProperties p) {
        UserRepository users = mock(UserRepository.class);
        User u = new User();
        u.setId(USER_ID);
        u.setEmail(EMAIL);
        u.setStatus(UserStatus.ACTIVE);
        u.setPasswordHash("h");
        when(users.findByEmailIgnoreCase(EMAIL)).thenReturn(Optional.of(u));
        when(users.findById(USER_ID)).thenReturn(Optional.of(u));
        JwtService jwt = mock(JwtService.class);
        when(jwt.createAccessToken(any())).thenReturn("jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(60));
        PasswordEncoder enc = mock(PasswordEncoder.class);
        when(enc.encode(any())).thenReturn("enc");
        return new AuthServiceImpl(users, enc, jwt, refresh, codes, p, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));
    }

    private static AuthServiceImpl service(VerificationCodeStore codes, SpenticalsProperties p) {
        return service(codes, new InMemoryRefreshTokenStore(), p);
    }

    // ---- BE-029 ----

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void secondSendIs429WithRetryAfterWithinTheCooldownAndLeavesThePendingOtpValid(String backend) {
        AuthServiceImpl s = service(backend(backend, new FakeStringRedisTemplate()), props(30));
        String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();

        assertThatThrownBy(() -> s.sendOtp(new OtpSendRequest(EMAIL)))
                .isInstanceOfSatisfying(TooManyRequestsException.class, e -> {
                    assertThat(e.getRetryAfterSeconds()).isBetween(1L, 30L);
                    assertThat(e.getMessage()).isEqualTo(
                            "Please wait " + e.getRetryAfterSeconds() + " seconds before requesting another code");
                });
        // the blocked request did not touch the pending OTP
        assertThat(s.verifyOtp(new OtpVerifyRequest(EMAIL, otp)).verified()).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void sendIsAllowedAgainAfterTheCooldownAndHammeringDoesNotExtendIt(String backend) throws Exception {
        AuthServiceImpl s = service(backend(backend, new FakeStringRedisTemplate()), props(1));
        s.sendOtp(new OtpSendRequest(EMAIL));
        Thread.sleep(500);
        assertThatThrownBy(() -> s.sendOtp(new OtpSendRequest(EMAIL))).isInstanceOf(TooManyRequestsException.class);
        Thread.sleep(700); // 1.2 s after the first send, although a blocked attempt happened at 0.5 s
        assertThat(s.sendOtp(new OtpSendRequest(EMAIL)).devOtp()).matches("\\d{6}");
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void twentyConcurrentSendsYieldExactlyOneSuccess(String backend) throws Exception {
        int n = 20;
        AuthServiceImpl s = service(backend(backend, new FakeStringRedisTemplate()), props(30));
        ExecutorService pool = Executors.newFixedThreadPool(n);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Boolean>> fs = new ArrayList<>();
        for (int i = 0; i < n; i++) {
            fs.add(pool.submit(() -> {
                go.await();
                try {
                    s.sendOtp(new OtpSendRequest(EMAIL));
                    return true;
                } catch (TooManyRequestsException e) {
                    return false;
                }
            }));
        }
        go.countDown();
        int ok = 0;
        for (Future<Boolean> f : fs) {
            ok += f.get(30, TimeUnit.SECONDS) ? 1 : 0;
        }
        pool.shutdownNow();
        assertThat(ok).isEqualTo(1);
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void cooldownZeroDisablesAndDestinationsAreIndependentAndVariantsShareOne(String backend) {
        AuthServiceImpl off = service(backend(backend, new FakeStringRedisTemplate()), props(0));
        for (int i = 0; i < 5; i++) {
            off.sendOtp(new OtpSendRequest(EMAIL));
        }

        AuthServiceImpl s = service(backend(backend, new FakeStringRedisTemplate()), props(30));
        s.sendOtp(new OtpSendRequest("a@example.com"));
        s.sendOtp(new OtpSendRequest("b@example.com")); // another destination: independent
        assertThatThrownBy(() -> s.sendOtp(new OtpSendRequest("  A@Example.COM "))) // same destination, other spelling
                .isInstanceOf(TooManyRequestsException.class);
        s.sendOtp(new OtpSendRequest("+91 12345 67890"));
        assertThatThrownBy(() -> s.sendOtp(new OtpSendRequest("+911234567890")))
                .isInstanceOf(TooManyRequestsException.class);
    }

    @Test
    void redisHoldsNoRawDestinationInTheCooldownKey() {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        AuthServiceImpl s = service(new RedisVerificationCodeStore(fake), props(30));
        s.sendOtp(new OtpSendRequest("victim@example.com"));
        assertThat(fake.data.keySet()).anyMatch(k -> k.startsWith("spenticals:vc:otp-cd:"));
        assertThat(fake.data.keySet()).noneMatch(k -> k.contains("victim"));
        assertThat(fake.scriptArgs).anyMatch(a -> a.contains("30000")); // TTL = cooldown
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void forgotPasswordIsExcludedFromTheCooldown(String backend) {
        AuthServiceImpl s = service(backend(backend, new FakeStringRedisTemplate()), props(30));
        for (int i = 0; i < 3; i++) {
            assertThat(s.forgotPassword(new ForgotPasswordRequest(EMAIL)).accepted()).isTrue();
            assertThat(s.forgotPassword(new ForgotPasswordRequest("nobody@example.com")).accepted()).isTrue();
        }
    }

    @Test
    void remainingTtlIsReportedByBothStores() {
        VerificationCodeStore mem = new InMemoryVerificationCodeStore();
        VerificationCodeStore red = new RedisVerificationCodeStore(new FakeStringRedisTemplate());
        for (VerificationCodeStore st : List.of(mem, red)) {
            assertThat(st.remainingTtl("otp-cd:x")).isEmpty();
            st.increment("otp-cd:x", Duration.ofSeconds(30));
            assertThat(st.remainingTtl("otp-cd:x").orElseThrow().toSeconds()).isBetween(28L, 30L);
        }
    }

    // ---- BE-024: the reset token comes back when the session store fails during a reset ----

    /** Refresh store whose revoke-all fails like a corrupted index / unavailable Redis. */
    private static RefreshTokenStore failingRevoke(RuntimeException failure) {
        InMemoryRefreshTokenStore base = new InMemoryRefreshTokenStore();
        return new RefreshTokenStore() {
            @Override
            public String create(UUID userId, Instant expiresAt) {
                return base.create(userId, expiresAt);
            }

            @Override
            public Optional<RefreshTokenSession> consume(String refreshToken) {
                return base.consume(refreshToken);
            }

            @Override
            public void revoke(String refreshToken) {
                base.revoke(refreshToken);
            }

            @Override
            public void revokeAllForUser(UUID userId) {
                throw failure;
            }
        };
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void failedRevokeRestoresTheResetTokenWithItsRemainingLifetimeAndAnswers503(String backend) {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        VerificationCodeStore codes = backend(backend, fake);
        SpenticalsProperties p = props(0);
        String token = service(codes, p).forgotPassword(new ForgotPasswordRequest(EMAIL)).devResetToken();

        for (RuntimeException failure : new RuntimeException[] {new RedisConnectionFailureException("down"),
                new SessionStoreUnavailableException("corrupt index")}) {
            AuthServiceImpl broken = service(codes, failingRevoke(failure), p);
            assertThatThrownBy(() -> broken.resetPassword(new ResetPasswordRequest(token, "newPass123")))
                    .isInstanceOf(SessionStoreUnavailableException.class);
            // the token is back (single use is intact: it works exactly once after the repair)
            assertThat(codes.remainingTtl("reset:" + token).orElseThrow().toMinutes()).isBetween(58L, 60L);
        }
        AuthServiceImpl repaired = service(codes, p);
        assertThat(repaired.resetPassword(new ResetPasswordRequest(token, "newPass123")).accepted()).isTrue();
        assertThatThrownBy(() -> repaired.resetPassword(new ResetPasswordRequest(token, "newPass123")))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void nonStoreFailuresDoNotRestoreTheToken() {
        VerificationCodeStore codes = new InMemoryVerificationCodeStore();
        SpenticalsProperties p = props(0);
        UUID gone = UUID.randomUUID();
        codes.put("reset:tok", gone.toString(), Duration.ofMinutes(5)); // user does not exist
        assertThatThrownBy(() -> service(codes, p).resetPassword(new ResetPasswordRequest("tok", "newPass123")))
                .hasMessage("User was not found");
        assertThat(codes.peek("reset:tok")).isEmpty();
    }
}
