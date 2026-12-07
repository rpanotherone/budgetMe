package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.auth.service.VerificationCodeStore;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.util.Map;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * General request limiter (17-lite) on the real app: memory stores here, subclassed by {@link RateLimitRedisE2ETest}
 * for a real Redis. Counters use a long window, so each test removes the fixed per-IP keys it used before and after
 * (they would otherwise outlive the run on a shared Redis).
 */
class RateLimitE2ETest {

    static final String[] RATE_ARGS = {
        "--spenticals.security.rate-limiter.enabled=true",
        "--spenticals.security.rate-limiter.window-seconds=3600",
        "--spenticals.security.rate-limiter.auth-requests-per-window-per-ip=4",
        "--spenticals.security.rate-limiter.requests-per-minute=3",
        "--spenticals.security.rate-limiter.write-requests-per-window-per-ip=1000",
        "--spenticals.security.login-throttle.max-failures-per-ip=1000000",
        "--spenticals.security.login-throttle.max-failures-per-identifier-ip=1000000",
        "--spenticals.security.otp-resend-cooldown-seconds=0",
    };
    private AuthApiHarness api;

    protected AuthApiHarness create(String... extra) throws Exception {
        String[] all = new String[RATE_ARGS.length + extra.length];
        System.arraycopy(RATE_ARGS, 0, all, 0, RATE_ARGS.length);
        System.arraycopy(extra, 0, all, RATE_ARGS.length, extra.length);
        return AuthApiHarness.memoryStrict(all);
    }

    private void start(String... extra) throws Exception {
        api = create(extra);
        reset();
    }

    private void reset() {
        VerificationCodeStore store = api.ctx.getBean(VerificationCodeStore.class);
        for (String ip : new String[] {"127.0.0.1", "0:0:0:0:0:0:0:1"}) { // whichever loopback the client used
            store.remove("rate:auth-ip|" + ip);
            store.remove("rate:w-ip|" + ip);
        }
    }

    @AfterEach
    void done() throws Exception {
        if (api != null) {
            reset();
            api.close();
            api = null;
        }
    }

    private static void assertLimited(HttpResponse<String> r) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(429);
        assertThat(header(r, "Content-Type")).startsWith("application/json");
        assertThat(header(r, "Retry-After")).isNotNull().matches("[0-9]+");
        assertThat(Long.parseLong(header(r, "Retry-After"))).isBetween(1L, 3600L);
        JsonNode b = json(r);
        assertThat(b.path("success").asBoolean(true)).isFalse();
        assertThat(b.path("data").isNull()).isTrue();
        assertThat(b.path("message").asText()).isEqualTo("Too many requests. Try again later.");
        assertThat(r.body()).doesNotContain("rate:");
    }

    @Test
    @DisplayName("RL-01 auth endpoints: the fifth POST /auth/** from one IP in the window is 429 with Retry-After")
    void authPerIp() throws Exception {
        start();
        for (int i = 0; i < 4; i++) {
            assertThat(api.login(uniqueEmail("rl01"), "Wrong-Password-" + i).statusCode()).isEqualTo(401);
        }
        assertLimited(api.login(uniqueEmail("rl01"), "Wrong-Password-x"));
        // a different auth endpoint shares the same per-IP budget
        assertLimited(api.post("/auth/otp/send", Map.of("destination", uniqueEmail("rl01"))));
    }

    @Test
    @DisplayName("RL-02 writes: the fourth write of one user is 429; another user and all reads are unaffected")
    void writesPerUser() throws Exception {
        start("--spenticals.security.rate-limiter.auth-requests-per-window-per-ip=1000");
        String a = api.register(uniqueEmail("rl02a")).path("accessToken").asText();
        String b = api.register(uniqueEmail("rl02b")).path("accessToken").asText();
        for (int i = 0; i < 3; i++) {
            assertThat(write(a, "A group " + i).statusCode()).isEqualTo(201);
        }
        assertLimited(write(a, "A group 4"));
        assertThat(write(b, "B group 1").statusCode()).isEqualTo(201); // other user: own budget
        for (int i = 0; i < 10; i++) { // reads are never limited
            assertThat(api.raw("GET", "/groups", null, null, a).statusCode()).isEqualTo(200);
        }
    }

    @Test
    @DisplayName("RL-03 per-IP write ceiling covers many users behind one address")
    void writesPerIp() throws Exception {
        start("--spenticals.security.rate-limiter.auth-requests-per-window-per-ip=1000",
                "--spenticals.security.rate-limiter.write-requests-per-window-per-ip=3");
        String a = api.register(uniqueEmail("rl03a")).path("accessToken").asText();
        String b = api.register(uniqueEmail("rl03b")).path("accessToken").asText();
        assertThat(write(a, "G1").statusCode()).isEqualTo(201);
        assertThat(write(b, "G2").statusCode()).isEqualTo(201);
        assertThat(write(a, "G3").statusCode()).isEqualTo(201);
        assertLimited(write(b, "G4"));
    }

    @Test
    @DisplayName("RL-04 rate-limiter.enabled=false turns it off")
    void disabled() throws Exception {
        start("--spenticals.security.rate-limiter.enabled=false");
        for (int i = 0; i < 12; i++) {
            assertThat(api.login(uniqueEmail("rl04"), "Wrong-Password-" + i).statusCode()).isEqualTo(401);
        }
    }

    @Test
    @DisplayName("RL-05 an unauthenticated write is not counted per user (it is refused 401 as before)")
    void unauthenticatedWriteIs401() throws Exception {
        start();
        for (int i = 0; i < 6; i++) {
            assertThat(write(null, "X").statusCode()).isEqualTo(401);
        }
    }

    private HttpResponse<String> write(String token, String name) {
        return api.raw("POST", "/groups", "application/json",
                "{\"name\":\"" + name + "\",\"type\":\"FAMILY\"}", token);
    }
}
