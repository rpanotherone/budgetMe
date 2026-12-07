package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.auth.dto.OtpSendRequest;
import com.spenticals.auth.dto.OtpVerifyRequest;
import com.spenticals.auth.dto.PasswordResetResponse;
import com.spenticals.auth.dto.ResetPasswordRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.CyclicBarrier;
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

/**
 * Concurrency regression tests for the OTP / reset-token flows, run against the in-memory store and the Redis store
 * (backed by the faithful {@link FakeStringRedisTemplate}). The gated store forces the interleaving that broke the
 * old peek-then-compare implementation: every verifier reads the stored OTP before any attempt is counted.
 */
class OtpConcurrencyTest {

    private static final String EMAIL = "user@example.com";
    private static final UUID USER_ID = UUID.fromString("11111111-2222-3333-4444-555555555555");

    /**
     * Delegating store that (a) makes every thread rendezvous right after its first peek of the OTP and (b) holds the
     * designated "late" thread on its next store operation until all other threads have finished.
     */
    static class GatedStore implements VerificationCodeStore {
        final VerificationCodeStore delegate;
        final CyclicBarrier afterPeek;
        final ThreadLocal<Boolean> late = ThreadLocal.withInitial(() -> false);
        final ThreadLocal<Boolean> peeked = ThreadLocal.withInitial(() -> false);
        final CountDownLatch othersDone;
        final AtomicInteger consumeCalls = new AtomicInteger();
        final List<Long> counts = Collections.synchronizedList(new ArrayList<>());

        GatedStore(VerificationCodeStore delegate, int parties, CountDownLatch othersDone) {
            this.delegate = delegate;
            this.afterPeek = new CyclicBarrier(parties);
            this.othersDone = othersDone;
        }

        private void holdIfLate() {
            if (peeked.get() && late.get()) {
                try {
                    othersDone.await(30, TimeUnit.SECONDS);
                } catch (InterruptedException e) {
                    throw new IllegalStateException(e);
                }
            }
        }

        @Override
        public void put(String key, String value, Duration ttl) {
            delegate.put(key, value, ttl);
        }

        @Override
        public Optional<String> consume(String key) {
            holdIfLate();
            consumeCalls.incrementAndGet();
            return delegate.consume(key);
        }

        @Override
        public Optional<String> peek(String key) {
            Optional<String> v = delegate.peek(key);
            if (v.isPresent() && key.startsWith("otp:") && !peeked.get()) {
                peeked.set(true);
                try {
                    afterPeek.await(30, TimeUnit.SECONDS);
                } catch (Exception e) {
                    throw new IllegalStateException(e);
                }
            }
            return v;
        }

        @Override
        public void remove(String key) {
            holdIfLate();
            delegate.remove(key);
        }

        @Override
        public void removeIfEquals(String key, String expectedValue) {
            holdIfLate();
            delegate.removeIfEquals(key, expectedValue);
        }

        @Override
        public java.util.Optional<Duration> remainingTtl(String key) {
            return delegate.remainingTtl(key);
        }

        @Override
        public long getCounter(String key) {
            return delegate.getCounter(key);
        }

        @Override
        public long increment(String key, Duration ttl) {
            holdIfLate();
            long n = delegate.increment(key, ttl);
            counts.add(n);
            return n;
        }
    }

    private static VerificationCodeStore backend(String name) {
        return "memory".equals(name)
                ? new InMemoryVerificationCodeStore()
                : new RedisVerificationCodeStore(new FakeStringRedisTemplate());
    }

    private static AuthServiceImpl service(VerificationCodeStore store, SpenticalsProperties props) {
        props.getSecurity().setOtpResendCooldownSeconds(0); // these tests resend on purpose; see OtpResendCooldownTest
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
        return new AuthServiceImpl(users, enc, jwt, new InMemoryRefreshTokenStore(), store, props, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));
    }

    private static String wrong(String otp, int i) {
        String c = String.format("%06d", (Integer.parseInt(otp) + 1 + i) % 1_000_000);
        return c.equals(otp) ? "999999" : c;
    }

    /** true = verification succeeded, false = rejected with the generic message. */
    private static boolean verify(AuthServiceImpl s, String otp) {
        try {
            return s.verifyOtp(new OtpVerifyRequest(EMAIL, otp)).verified();
        } catch (BadRequestException e) {
            assertThat(e.getMessage()).isEqualTo("OTP is invalid or expired");
            return false;
        }
    }

    private static int countTrue(List<Future<Boolean>> results) throws Exception {
        int n = 0;
        for (Future<Boolean> f : results) {
            n += f.get(60, TimeUnit.SECONDS) ? 1 : 0;
        }
        return n;
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void correctGuessAfterLimitExhaustedIsRejectedEvenIfAlreadyInFlight(String backend) throws Exception {
        int n = 30;
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        int max = props.getSecurity().getOtpMaxAttempts();
        for (int trial = 0; trial < 5; trial++) {
            CountDownLatch othersDone = new CountDownLatch(n - 1);
            GatedStore store = new GatedStore(backend(backend), n, othersDone);
            AuthServiceImpl s = service(store, props);
            String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();

            ExecutorService pool = Executors.newFixedThreadPool(n);
            List<Future<Boolean>> results = new ArrayList<>();
            for (int i = 0; i < n; i++) {
                final int idx = i;
                final boolean correct = idx == n - 1;
                results.add(pool.submit((Callable<Boolean>) () -> {
                    store.late.set(correct);
                    try {
                        return verify(s, correct ? otp : wrong(otp, idx));
                    } finally {
                        if (!correct) {
                            othersDone.countDown();
                        }
                    }
                }));
            }
            int successes = countTrue(results);
            pool.shutdownNow();
            assertThat(successes).as("the correct guess arrived after the limit was exhausted").isZero();
            // Every attempt is counted before it is evaluated; only counts 1..max may ever be compared.
            long evaluated = store.counts.stream().filter(c -> c <= max).count();
            assertThat(evaluated).isLessThanOrEqualTo(max);
            assertThat(store.consumeCalls.get()).as("no guess reached the consume step").isZero();
        }
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void concurrentVerifiesOfTheSameCorrectOtpSucceedExactlyOnce(String backend) throws Exception {
        int n = 10;
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        props.getSecurity().setOtpMaxAttempts(100); // isolate single-use from the attempt limit
        for (int trial = 0; trial < 15; trial++) {
            GatedStore store = new GatedStore(backend(backend), n, new CountDownLatch(0));
            AuthServiceImpl s = service(store, props);
            String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
            ExecutorService pool = Executors.newFixedThreadPool(n);
            List<Future<Boolean>> results = new ArrayList<>();
            for (int i = 0; i < n; i++) {
                results.add(pool.submit(() -> verify(s, otp)));
            }
            int successes = countTrue(results);
            pool.shutdownNow();
            assertThat(successes).as("exactly one verifier may spend the OTP (trial " + trial + ")").isEqualTo(1);
            assertThat(verify(s, otp)).isFalse();
        }
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void concurrentResetTokenUseSucceedsExactlyOnce(String backend) throws Exception {
        int n = 10;
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        AuthServiceImpl s = service(backend(backend), props);
        for (int trial = 0; trial < 15; trial++) {
            String token = s.forgotPassword(new ForgotPasswordRequest(EMAIL)).devResetToken();
            CyclicBarrier start = new CyclicBarrier(n);
            ExecutorService pool = Executors.newFixedThreadPool(n);
            List<Future<Boolean>> results = new ArrayList<>();
            for (int i = 0; i < n; i++) {
                results.add(pool.submit(() -> {
                    start.await();
                    try {
                        return s.resetPassword(new ResetPasswordRequest(token, "newPass123")).accepted();
                    } catch (BadRequestException e) {
                        return false;
                    }
                }));
            }
            int successes = countTrue(results);
            pool.shutdownNow();
            assertThat(successes).isEqualTo(1);
        }
    }

    // ---- B3: what is actually stored ----

    @Test
    void redisValuesContainNoRawOtpOrEmailExceptOtpVerifiedDestination() {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        AuthServiceImpl s = service(new RedisVerificationCodeStore(fake), props);
        String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        s.forgotPassword(new ForgotPasswordRequest(EMAIL));
        // registration OTP digest + (dev flag) reset token + reset-OTP entry; none holds the email or the code in clear
        assertThat(fake.data.values()).hasSize(3).noneMatch(c -> c.value().contains("@") || c.value().equals(otp));
        s.verifyOtp(new OtpVerifyRequest(EMAIL, otp)); // creates the otp-verified entry (destination kept on purpose)
        long withEmail = fake.data.values().stream().filter(c -> c.value().contains("@")).count();
        assertThat(withEmail).as("only the otp-verified value may contain the destination").isEqualTo(1);
        assertThat(fake.data.values()).noneMatch(c -> c.value().equals(otp));
    }

    @Test
    void legacyOrCorruptResetValuesFailClosedAs400() {
        for (String bad : new String[] {"user@example.com", "garbage", "", "not-a-uuid"}) {
            VerificationCodeStore store = new InMemoryVerificationCodeStore();
            store.put("reset:tok", bad, Duration.ofMinutes(5));
            AuthServiceImpl s = service(store, new SpenticalsProperties());
            assertThatThrownBy(() -> s.resetPassword(new ResetPasswordRequest("tok", "newPass123")))
                    .isInstanceOf(BadRequestException.class)
                    .hasMessage("Password reset token is invalid or expired");
        }
    }

    @Test
    void legacyPlaintextOtpValueIsRejected() {
        VerificationCodeStore store = new InMemoryVerificationCodeStore();
        AuthServiceImpl s = service(store, new SpenticalsProperties());
        store.put("otp:" + EMAIL, "123456", Duration.ofMinutes(5)); // pre-hardening format
        assertThat(verify(s, "123456")).isFalse();
    }

    // ---- B4: forgot-password does the same store work for every account state ----

    @Test
    void forgotPasswordDoesOneStoreRoundTripAndGivesSameResponseForEveryAccountStateWhenStoreIsDown() {
        List<String> ops = new ArrayList<>();
        VerificationCodeStore down = new VerificationCodeStore() {
            private RuntimeException fail(String op) {
                ops.add(op);
                try {
                    Thread.sleep(150);
                } catch (InterruptedException ignored) {
                    Thread.currentThread().interrupt();
                }
                return new RedisConnectionFailureException("down");
            }

            @Override
            public void put(String key, String value, Duration ttl) {
                throw fail("put");
            }

            @Override
            public Optional<String> consume(String key) {
                throw fail("consume");
            }

            @Override
            public Optional<String> peek(String key) {
                throw fail("peek");
            }

            @Override
            public void remove(String key) {
                throw fail("remove");
            }

            @Override
            public void removeIfEquals(String key, String expectedValue) {
                throw fail("removeIfEquals");
            }

            @Override
            public java.util.Optional<Duration> remainingTtl(String key) {
                throw fail("remainingTtl");
            }

            @Override
            public long getCounter(String key) {
                throw fail("getCounter");
            }

            @Override
            public long increment(String key, Duration ttl) {
                throw fail("increment");
            }
        };
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        UserRepository users = mock(UserRepository.class);
        User active = new User();
        active.setId(USER_ID);
        active.setStatus(UserStatus.ACTIVE);
        when(users.findByEmailIgnoreCase(EMAIL)).thenReturn(Optional.of(active));
        when(users.findByEmailIgnoreCase("nobody@example.com")).thenReturn(Optional.empty());
        AuthServiceImpl s = new AuthServiceImpl(users, mock(PasswordEncoder.class), mock(JwtService.class),
                new InMemoryRefreshTokenStore(), down, props, org.mockito.Mockito.mock(com.spenticals.groups.service.PersonalGroupService.class));

        PasswordResetResponse[] r = new PasswordResetResponse[2];
        String[] who = {EMAIL, "nobody@example.com"};
        for (int i = 0; i < 2; i++) {
            ops.clear();
            r[i] = s.forgotPassword(new ForgotPasswordRequest(who[i]));
            // Structural check (no wall-clock assertions, so it cannot flake on a loaded machine): identical work =>
            // identical timing, whatever the store latency.
            assertThat(ops).as("exactly one store round-trip for " + who[i]).hasSize(1);
        }
        assertThat(r[0]).isEqualTo(r[1]).isEqualTo(new PasswordResetResponse(true, null));
    }

    // ---- L1: a late lockout must not delete a freshly resent OTP ----

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void lateLockoutDoesNotDeleteResentOtp(String backend) {
        VerificationCodeStore store = backend(backend);
        store.put("otp:x", "digest-old", Duration.ofMinutes(5));
        store.put("otp:x", "digest-new", Duration.ofMinutes(5)); // resend
        store.removeIfEquals("otp:x", "digest-old"); // late lockout of the old code
        assertThat(store.peek("otp:x")).contains("digest-new");
        store.removeIfEquals("otp:x", "digest-new");
        assertThat(store.peek("otp:x")).isEmpty();
        store.removeIfEquals("otp:missing", "whatever"); // no-op
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void fifthWrongGuessAfterResendKeepsTheFreshOtp(String backend) {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        VerificationCodeStore store = backend(backend);
        AuthServiceImpl s = service(store, props);
        String old = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        for (int i = 0; i < 4; i++) {
            assertThat(verify(s, wrong(old, i))).isFalse();
        }
        // The 5th wrong guess has already counted (INCR) when the user resends: emulate by a store that
        // resends between the count and the lockout.
        VerificationCodeStore racing = new VerificationCodeStore() {
            boolean resent;
            String fresh;

            @Override
            public void put(String key, String value, Duration ttl) {
                store.put(key, value, ttl);
            }

            @Override
            public Optional<String> consume(String key) {
                return store.consume(key);
            }

            @Override
            public Optional<String> peek(String key) {
                Optional<String> v = store.peek(key);
                return v;
            }

            @Override
            public void remove(String key) {
                store.remove(key);
            }

            @Override
            public void removeIfEquals(String key, String expectedValue) {
                store.removeIfEquals(key, expectedValue);
            }

            @Override
            public java.util.Optional<Duration> remainingTtl(String key) {
                return store.remainingTtl(key);
            }

            @Override
            public long getCounter(String key) {
                return store.getCounter(key);
            }

            @Override
            public long increment(String key, Duration ttl) {
                long n = store.increment(key, ttl);
                if (n >= props.getSecurity().getOtpMaxAttempts() && !resent) {
                    resent = true;
                    fresh = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp(); // resend lands after the count
                }
                return n;
            }
        };
        AuthServiceImpl racingService = service(racing, props);
        assertThat(verify(racingService, wrong(old, 99))).isFalse(); // 5th wrong guess; resend happens mid-flight
        // fresh OTP survived: it is still present
        assertThat(store.peek("otp:" + EMAIL)).isPresent();
    }

    @Test
    void otpDigestIsHmacNotPlainSha256() {
        FakeStringRedisTemplate fake = new FakeStringRedisTemplate();
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        props.getSecurity().getJwt().setSecret("secret-A");
        AuthServiceImpl a = service(new RedisVerificationCodeStore(fake), props);
        String otp = a.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        String stored = fake.data.values().iterator().next().value();
        assertThat(stored).matches("[0-9a-f]{64}")
                .isNotEqualTo(RedisKeys.sha256Hex("otp|secret-A|" + EMAIL + "|" + otp))
                .isNotEqualTo(RedisKeys.sha256Hex(otp));
        // same store, other secret: the OTP no longer verifies (rotating JWT_SECRET invalidates outstanding OTPs)
        SpenticalsProperties other = new SpenticalsProperties();
        other.getSecurity().getJwt().setSecret("secret-B");
        assertThat(verify(service(new RedisVerificationCodeStore(fake), other), otp)).isFalse();
        assertThat(verify(a, otp)).isTrue();
    }

    // ---- B-2: a burst of identical correct verifies never burns the OTP ----

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void identicalCorrectBurstsAboveTheLimitStillSucceedExactlyOnce(String backend) throws Exception {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true); // default max attempts (5): bursts of 10 and 20 exceed it
        for (int n : new int[] {5, 10, 20}) {
            for (int trial = 0; trial < 20; trial++) {
                GatedStore store = new GatedStore(backend(backend), n, new CountDownLatch(0));
                AuthServiceImpl s = service(store, props);
                String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
                ExecutorService pool = Executors.newFixedThreadPool(n);
                List<Future<Boolean>> results = new ArrayList<>();
                for (int i = 0; i < n; i++) {
                    results.add(pool.submit(() -> verify(s, otp)));
                }
                int successes = countTrue(results);
                pool.shutdownNow();
                assertThat(successes).as("n=" + n + " trial " + trial).isEqualTo(1);
            }
        }
    }

    // ---- B-3: the attempts counter belongs to one OTP; resend is atomic ----

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void resendGivesTheNewOtpAFreshCounterAndStaleAttemptsCannotTouchIt(String backend) {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        VerificationCodeStore store = backend(backend);
        AuthServiceImpl s = service(store, props);
        String old = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        for (int i = 0; i < 4; i++) {
            assertThat(verify(s, wrong(old, i))).isFalse(); // stale counter now at 4 for the old OTP
        }
        String fresh = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        // fresh OTP: a full set of 4 wrong guesses is still allowed, and the correct one still works afterwards
        for (int i = 0; i < 4; i++) {
            assertThat(verify(s, wrong(fresh, i))).isFalse();
        }
        assertThat(verify(s, fresh)).isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void verifyThatPeekedTheNewDigestNeverUsesTheStaleCounter(String backend) {
        // Deterministic version of the old window: 4 wrong guesses exist, then a resend lands between "peek" and the
        // counter increment of another verify (wrong guess). Old behaviour: stale counter hit the limit and the fresh
        // OTP was deleted. Now the counter is keyed by the digest that was peeked.
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        VerificationCodeStore store = backend(backend);
        AuthServiceImpl s = service(store, props);
        String old = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        for (int i = 0; i < 4; i++) {
            assertThat(verify(s, wrong(old, i))).isFalse();
        }
        String[] fresh = new String[1];
        VerificationCodeStore racing = new VerificationCodeStore() {
            boolean done;

            @Override
            public void put(String key, String value, Duration ttl) {
                store.put(key, value, ttl);
            }

            @Override
            public Optional<String> consume(String key) {
                return store.consume(key);
            }

            @Override
            public Optional<String> peek(String key) {
                Optional<String> v = store.peek(key);
                if (key.startsWith("otp:") && !done) {
                    done = true;
                    fresh[0] = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp(); // resend right after our peek
                }
                return v; // we hold the OLD digest, the store already has the new one
            }

            @Override
            public void remove(String key) {
                store.remove(key);
            }

            @Override
            public void removeIfEquals(String key, String expectedValue) {
                store.removeIfEquals(key, expectedValue);
            }

            @Override
            public java.util.Optional<Duration> remainingTtl(String key) {
                return store.remainingTtl(key);
            }

            @Override
            public long getCounter(String key) {
                return store.getCounter(key);
            }

            @Override
            public long increment(String key, Duration ttl) {
                return store.increment(key, ttl);
            }
        };
        assertThat(verify(service(racing, props), wrong(old, 50))).isFalse(); // 5th wrong guess on the OLD otp
        assertThat(verify(s, fresh[0])).as("fresh OTP survives the stale lockout").isTrue();
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void exhaustedOtpStaysRejectedForCorrectCode(String backend) {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        AuthServiceImpl s = service(backend(backend), props);
        String otp = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        for (int i = 0; i < 12; i++) {
            assertThat(verify(s, wrong(otp, i))).isFalse();
        }
        assertThat(verify(s, otp)).isFalse();
    }

    // ---- T-1: tests that kill the mutant "counter not bound to the digest + non-atomic reset on resend" ----

    /** Delegating store with hooks, used to pin the counter binding and the resend interleaving deterministically. */
    static class HookedStore implements VerificationCodeStore {
        final VerificationCodeStore delegate;
        final List<String> incrementKeys = Collections.synchronizedList(new ArrayList<>());
        Runnable afterOtpPut = () -> { };

        HookedStore(VerificationCodeStore delegate) {
            this.delegate = delegate;
        }

        @Override
        public void put(String key, String value, Duration ttl) {
            delegate.put(key, value, ttl);
            if (key.startsWith("otp:")) {
                Runnable hook = afterOtpPut;
                afterOtpPut = () -> { };
                hook.run(); // runs after the new digest is visible and before sendOtp does anything else
            }
        }

        @Override
        public Optional<String> consume(String key) {
            return delegate.consume(key);
        }

        @Override
        public Optional<String> peek(String key) {
            return delegate.peek(key);
        }

        @Override
        public void remove(String key) {
            delegate.remove(key);
        }

        @Override
        public void removeIfEquals(String key, String expectedValue) {
            delegate.removeIfEquals(key, expectedValue);
        }

        @Override
        public java.util.Optional<Duration> remainingTtl(String key) {
            return delegate.remainingTtl(key);
        }

        @Override
        public long getCounter(String key) {
            return delegate.getCounter(key);
        }

        @Override
        public long increment(String key, Duration ttl) {
            incrementKeys.add(key);
            return delegate.increment(key, ttl);
        }
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void attemptsCounterKeyContainsTheOtpDigestAndChangesOnResend(String backend) {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        HookedStore store = new HookedStore(backend(backend));
        AuthServiceImpl s = service(store, props);

        String first = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        String firstDigest = store.peek("otp:" + EMAIL).orElseThrow();
        verify(s, wrong(first, 0));
        String second = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        String secondDigest = store.peek("otp:" + EMAIL).orElseThrow();
        verify(s, wrong(second, 0));

        assertThat(firstDigest).isNotEqualTo(secondDigest);
        assertThat(store.incrementKeys).hasSize(2);
        assertThat(store.incrementKeys.get(0)).contains(firstDigest);
        assertThat(store.incrementKeys.get(1)).contains(secondDigest);
        assertThat(store.incrementKeys.get(0)).isNotEqualTo(store.incrementKeys.get(1));
    }

    @ParameterizedTest
    @ValueSource(strings = {"memory", "redis"})
    void staleCounterCannotLockOutAFreshOtpPublishedByAResend(String backend) {
        SpenticalsProperties props = new SpenticalsProperties();
        props.getSecurity().setExposeDevCodes(true);
        HookedStore store = new HookedStore(backend(backend));
        AuthServiceImpl s = service(store, props);
        String old = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();
        for (int i = 0; i < 4; i++) {
            assertThat(verify(s, wrong(old, i))).isFalse(); // counter for the old OTP is at max-1
        }
        // The instant the new digest is published (before the resend does anything else), another request guesses
        // wrong. With a counter that is not bound to the digest this would be the 5th attempt and would delete the
        // fresh OTP; bound to the digest it is attempt 1 of the new OTP.
        store.afterOtpPut = () -> assertThat(verify(s, "000000".equals(old) ? "111111" : "000000")).isFalse();
        String fresh = s.sendOtp(new OtpSendRequest(EMAIL)).devOtp();

        assertThat(store.peek("otp:" + EMAIL)).as("fresh OTP survived").isPresent();
        assertThat(verify(s, fresh)).as("fresh OTP verifies").isTrue();
    }
}
