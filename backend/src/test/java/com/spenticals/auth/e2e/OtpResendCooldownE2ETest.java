package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Callable;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;

/**
 * OTP resend cooldown (BE-029): at most one {@code otp/send} per destination per window, 429 + Retry-After otherwise.
 * IDs OT-API-xx in docs/TEST_CASES_LOGIN_LOGOUT.md. This class runs with a 3 s cooldown so the "allowed again" case is
 * quick; the 30 s default, 0 = off and the 0..600 validation are in OtpCooldownConfigE2ETest. Subclassed by
 * {@link OtpResendCooldownRedisE2ETest} to run the same cases against a real Redis.
 */
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class OtpResendCooldownE2ETest {

    static final int COOLDOWN = 3;
    static final String[] BASE = {
        "--spenticals.security.otp-resend-cooldown-seconds=" + COOLDOWN,
        "--spenticals.security.otp-max-attempts=3",
        "--spenticals.security.login-throttle.max-failures-per-ip=1000000",
    };
    protected AuthApiHarness api;

    protected AuthApiHarness create() throws Exception {
        return AuthApiHarness.memoryStrict(BASE);
    }

    @BeforeAll
    void init() throws Exception {
        api = create();
    }

    @AfterAll
    void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private HttpResponse<String> send(String destination) {
        return api.post("/auth/otp/send", Map.of("destination", destination));
    }

    private static String otpOf(HttpResponse<String> r) {
        return data(r).path("devOtp").asText();
    }

    private static void assertCooldown(HttpResponse<String> r) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(429);
        assertThat(header(r, "Retry-After")).isNotNull().matches("\\d+");
        assertThat(Long.parseLong(header(r, "Retry-After"))).isBetween(1L, (long) COOLDOWN);
        assertThat(json(r).path("success").asBoolean(true)).isFalse();
        assertThat(json(r).path("data").isNull()).isTrue();
        assertThat(json(r).path("message").asText()).startsWith("Please wait ").endsWith(" seconds before requesting another code");
        assertThat(r.body()).doesNotContain("devOtp").doesNotContainPattern("\"\\d{6}\"");
    }

    @Test
    @DisplayName("OT-API-01 the first send for a destination is never blocked")
    void firstSendAllowed() {
        HttpResponse<String> r = send(uniqueEmail("ot01"));
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(otpOf(r)).matches("\\d{6}");
    }

    @Test
    @DisplayName("OT-API-02 a second send inside the cooldown is 429 with Retry-After and no code in the body")
    void secondSendBlocked() {
        String dest = uniqueEmail("ot02");
        assertThat(send(dest).statusCode()).isEqualTo(200);
        assertCooldown(send(dest));
        assertCooldown(send(dest)); // hammering stays blocked
    }

    @Test
    @DisplayName("OT-API-03 the pending OTP stays valid after a blocked resend")
    void pendingOtpSurvivesBlockedResend() {
        String dest = uniqueEmail("ot03");
        String a = otpOf(send(dest));
        assertCooldown(send(dest));
        HttpResponse<String> verify = api.post("/auth/otp/verify", Map.of("destination", dest, "otp", a));
        assertThat(verify.statusCode()).isEqualTo(200);
        assertThat(data(verify).path("verified").asBoolean()).isTrue();
    }

    @Test
    @DisplayName("OT-API-04 after the cooldown a resend is allowed and the new code replaces the old one")
    void allowedAgainAfterCooldown() throws Exception {
        String dest = uniqueEmail("ot04");
        String first = otpOf(send(dest));
        assertCooldown(send(dest));
        HttpResponse<String> again = null;
        long deadline = System.currentTimeMillis() + (COOLDOWN + 6) * 1000L;
        while (System.currentTimeMillis() < deadline) { // poll instead of a fixed sleep
            again = send(dest);
            if (again.statusCode() == 200) {
                break;
            }
            Thread.sleep(250);
        }
        assertThat(again.statusCode()).as("allowed after the cooldown").isEqualTo(200);
        String second = otpOf(again);
        if (!first.equals(second)) { // 1-in-a-million collision guard
            assertThat(api.post("/auth/otp/verify", Map.of("destination", dest, "otp", first)).statusCode())
                    .as("old code replaced").isEqualTo(400);
        }
        assertThat(api.post("/auth/otp/verify", Map.of("destination", dest, "otp", second)).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("OT-API-05 the cooldown is per destination")
    void perDestination() {
        String x = uniqueEmail("ot05x");
        String y = uniqueEmail("ot05y");
        assertThat(send(x).statusCode()).isEqualTo(200);
        assertThat(send(y).statusCode()).isEqualTo(200);
        assertCooldown(send(x));
        assertCooldown(send(y));
    }

    @Test
    @DisplayName("OT-API-06 e-mail case, surrounding spaces and phone spaces cannot bypass the cooldown")
    void normalisationCannotBypass() {
        String mail = uniqueEmail("ot06");
        assertThat(send(mail).statusCode()).isEqualTo(200);
        assertCooldown(send(mail.toUpperCase()));
        assertCooldown(send("  " + mail + "  "));
        String phone = "98" + String.format("%08d", Math.abs(mail.hashCode()) % 100_000_000);
        assertThat(send(phone).statusCode()).isEqualTo(200);
        assertCooldown(send(phone.substring(0, 5) + " " + phone.substring(5)));
    }

    @Test
    @DisplayName("OT-API-07 enumeration-safe: a registered and an unregistered destination get the same 429")
    void sameResponseForKnownAndUnknown() {
        String known = uniqueEmail("ot07k");
        api.register(known);
        String unknown = uniqueEmail("ot07u");
        send(known);
        send(unknown);
        HttpResponse<String> a = send(known);
        HttpResponse<String> b = send(unknown);
        assertCooldown(a);
        assertCooldown(b);
        assertThat(a.statusCode()).isEqualTo(b.statusCode());
        assertThat(json(a).path("message").asText().replaceAll("\\d+", "N"))
                .isEqualTo(json(b).path("message").asText().replaceAll("\\d+", "N"));
        assertThat(a.headers().map().keySet()).isEqualTo(b.headers().map().keySet());
    }

    @Test
    @DisplayName("OT-API-08 forgot-password is not covered by the cooldown (always the generic 200)")
    void forgotPasswordUnaffected() {
        String email = uniqueEmail("ot08");
        api.register(email);
        assertThat(send(email).statusCode()).isEqualTo(200);
        for (int i = 0; i < 4; i++) {
            HttpResponse<String> f = api.post("/auth/password/forgot", Map.of("destination", email));
            assertThat(f.statusCode()).isEqualTo(200);
        }
        String unknown = uniqueEmail("ot08u");
        for (int i = 0; i < 3; i++) {
            assertThat(api.post("/auth/password/forgot", Map.of("destination", unknown)).statusCode()).isEqualTo(200);
        }
        // and a forgot request does not start a cooldown for otp/send
        String other = uniqueEmail("ot08o");
        api.post("/auth/password/forgot", Map.of("destination", other));
        assertThat(send(other).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("OT-API-10 concurrency: 10 parallel sends to one destination -> exactly one 200, nine 429; the 200's code verifies")
    void concurrentResends() throws Exception {
        String dest = uniqueEmail("ot10");
        List<Callable<HttpResponse<String>>> tasks = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            tasks.add(() -> send(dest));
        }
        List<HttpResponse<String>> rs = Race.run(tasks);
        List<HttpResponse<String>> ok = rs.stream().filter(r -> r.statusCode() == 200).toList();
        assertThat(ok).hasSize(1);
        assertThat(rs.stream().filter(r -> r.statusCode() == 429).count()).isEqualTo(9);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", dest, "otp", otpOf(ok.get(0)))).statusCode())
                .isEqualTo(200);
    }

    @Test
    @DisplayName("OT-API-11 a blocked resend does not touch the wrong-guess counter (2 wrong + 429 + right code = still valid)")
    void blockedResendDoesNotChangeAttemptCounter() {
        String dest = uniqueEmail("ot11");
        String otp = otpOf(send(dest));
        String wrong = AuthApiHarness.wrongOtp(otp);
        for (int i = 0; i < 2; i++) {
            assertThat(api.post("/auth/otp/verify", Map.of("destination", dest, "otp", wrong)).statusCode()).isEqualTo(400);
        }
        assertCooldown(send(dest));
        assertThat(api.post("/auth/otp/verify", Map.of("destination", dest, "otp", otp)).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("OT-API-14 validation errors (blank / control chars) are 400 and do not start a cooldown")
    void invalidDestinationDoesNotConsumeCooldown() {
        assertThat(api.post("/auth/otp/send", Map.of("destination", "")).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/otp/send", Map.of("destination", "a\u0000b@example.com")).statusCode()).isEqualTo(400);
        String dest = uniqueEmail("ot14");
        assertThat(send(dest).statusCode()).isEqualTo(200);
    }
}
