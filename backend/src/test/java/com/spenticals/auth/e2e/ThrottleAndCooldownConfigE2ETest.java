package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.net.http.HttpResponse;
import java.util.Map;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Configuration-driven cases of the lockout (BE-042) and the OTP resend cooldown (BE-029): defaults, 0 = off, validation,
 * window expiry, the per-identifier and per-IP backstops. Each case boots its own app (memory stores) because the
 * setting under test is the point. IDs LK-API-12.. and OT-API-09/12/15/16.
 */
class ThrottleAndCooldownConfigE2ETest {

    private static final String P = "--spenticals.security.";
    private static final String HIGH = "1000000";

    @Test
    @DisplayName("OT-API-15 the default OTP resend cooldown is 30 s (Retry-After 25..30)")
    void defaultCooldownIsThirtySeconds() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict()) {
            String dest = uniqueEmail("cfg15");
            assertThat(api.post("/auth/otp/send", Map.of("destination", dest)).statusCode()).isEqualTo(200);
            HttpResponse<String> blocked = api.post("/auth/otp/send", Map.of("destination", dest));
            assertThat(blocked.statusCode()).isEqualTo(429);
            assertThat(Long.parseLong(header(blocked, "Retry-After"))).isBetween(25L, 30L);
        }
    }

    @Test
    @DisplayName("OT-API-09 cooldown 0 disables the limit")
    void zeroDisablesCooldown() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "otp-resend-cooldown-seconds=0")) {
            String dest = uniqueEmail("cfg09");
            for (int i = 0; i < 5; i++) {
                assertThat(api.post("/auth/otp/send", Map.of("destination", dest)).statusCode()).isEqualTo(200);
            }
        }
    }

    @Test
    @DisplayName("OT-API-16 the cooldown is validated: values outside 0..600 stop the application from starting")
    void invalidCooldownFailsFast() {
        for (String bad : new String[] {"601", "-1", "99999"}) {
            assertThatThrownBy(() -> AuthApiHarness.memoryStrict(P + "otp-resend-cooldown-seconds=" + bad).close())
                    .as("cooldown=" + bad).isInstanceOf(Throwable.class);
        }
        // the documented boundaries are accepted
        for (String ok : new String[] {"0", "1", "600"}) {
            try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "otp-resend-cooldown-seconds=" + ok)) {
                assertThat(api.post("/auth/otp/send", Map.of("destination", uniqueEmail("cfgv"))).statusCode())
                        .as("cooldown=" + ok).isEqualTo(200);
            } catch (Exception e) {
                throw new AssertionError("cooldown=" + ok + " must be accepted", e);
            }
        }
    }

    @Test
    @DisplayName("OT-API-12 Redis outage: otp/send is 503 generic (never a 429, never a 200 without a stored code)")
    void otpSendDuringRedisOutage() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(); AuthApiHarness down = api.redisDown()) {
            HttpResponse<String> r = down.post("/auth/otp/send", Map.of("destination", uniqueEmail("cfg12")));
            assertThat(r.statusCode()).isEqualTo(503);
            assertThat(json(r).path("message").asText()).isEqualTo("Service temporarily unavailable. Please try again later.");
            assertThat(r.body()).doesNotContain("devOtp");
        }
    }

    @Test
    @DisplayName("LK-API-12 login-throttle.enabled=false: 12 wrong passwords (more than the default limit of 10) stay plain 401 and the right password works")
    void throttleCanBeDisabled() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "login-throttle.enabled=false")) {
            String email = uniqueEmail("cfg-lk12");
            api.register(email);
            for (int i = 0; i < 12; i++) {
                assertThat(api.login(email, "Wrong-" + i).statusCode()).isEqualTo(401);
            }
            assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
        }
    }

    @Test
    @DisplayName("LK-API-13 the lock ends with the window: window=1 min -> Retry-After <= 60, correct password works again within ~70 s")
    void lockExpiresWithWindow() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "login-throttle.window-minutes=1",
                P + "login-throttle.max-failures-per-identifier-ip=3", P + "login-throttle.max-failures-per-ip=" + HIGH)) {
            String email = uniqueEmail("cfg-lk13");
            api.register(email);
            for (int i = 0; i < 3; i++) {
                assertThat(api.login(email, "Wrong-" + i).statusCode()).isEqualTo(401);
            }
            HttpResponse<String> locked = api.login(email, PASSWORD);
            assertThat(locked.statusCode()).isEqualTo(429);
            assertThat(Long.parseLong(header(locked, "Retry-After"))).isBetween(1L, 60L);
            assertThat(json(locked).path("message").asText()).endsWith("Try again in 1 minute.");

            long deadline = System.currentTimeMillis() + 80_000;
            int status = 429;
            while (status == 429 && System.currentTimeMillis() < deadline) {
                Thread.sleep(2000);
                status = api.login(email, PASSWORD).statusCode();
            }
            assertThat(status).as("lock must expire with the fixed window").isEqualTo(200);
        }
    }

    @Test
    @DisplayName("LK-API-14 per-identifier backstop (limit 5 across all IPs): the 6th attempt is 429 even with the correct password")
    void perIdentifierBackstop() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "login-throttle.max-failures-per-identifier=5",
                P + "login-throttle.max-failures-per-identifier-ip=" + HIGH, P + "login-throttle.max-failures-per-ip=" + HIGH)) {
            String email = uniqueEmail("cfg-lk14");
            api.register(email);
            for (int i = 0; i < 5; i++) {
                assertThat(api.login(email, "Wrong-" + i).statusCode()).isEqualTo(401);
            }
            assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(429);
            assertThat(api.login(uniqueEmail("cfg-lk14b"), PASSWORD).statusCode()).as("other identifiers unaffected")
                    .isEqualTo(401);
        }
    }

    @Test
    @DisplayName("LK-API-15 per-IP backstop (limit 5): spraying 5 different usernames locks the IP, a legitimate login is 429 too")
    void perIpBackstop() throws Exception {
        try (AuthApiHarness api = AuthApiHarness.memoryStrict(P + "login-throttle.max-failures-per-ip=5",
                P + "login-throttle.max-failures-per-identifier-ip=" + HIGH, P + "login-throttle.max-failures-per-identifier=" + HIGH)) {
            String legit = uniqueEmail("cfg-lk15");
            api.register(legit);
            for (int i = 0; i < 5; i++) {
                assertThat(api.login(uniqueEmail("spray" + i), "x" + i + "xxxxxxx").statusCode()).isEqualTo(401);
            }
            HttpResponse<String> r = api.login(legit, PASSWORD);
            assertThat(r.statusCode()).isEqualTo(429);
            assertThat(header(r, "Retry-After")).matches("\\d+");
            // registration and OTP are not part of the login lockout
            assertThat(api.post("/auth/otp/send", Map.of("destination", uniqueEmail("cfg-lk15o"))).statusCode()).isEqualTo(200);
        }
    }
}
