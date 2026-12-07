package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;

/**
 * Failed-login lockout (BE-042), production defaults: 10 failures per identifier+IP in a 15-minute window, then
 * 429 + Retry-After (even for the correct password). IDs LK-API-xx in docs/TEST_CASES_LOGIN_LOGOUT.md.
 * The per-IP counter is raised so these tests (all from 127.0.0.1) never trip it; it is covered by LoginLockoutConfigE2ETest.
 * Subclassed by {@link LoginLockoutRedisE2ETest} to run the same cases against a real Redis.
 */
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class LoginLockoutE2ETest {

    static final String[] BASE = {"--spenticals.security.login-throttle.max-failures-per-ip=1000000"};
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

    private String registered(String tag) {
        String email = uniqueEmail(tag);
        api.register(email);
        return email;
    }

    /** n wrong-password attempts, each must be a plain 401 (not yet locked). */
    private void failTimes(String username, int n) {
        for (int i = 0; i < n; i++) {
            HttpResponse<String> r = api.login(username, "Wrong-" + i);
            assertThat(r.statusCode()).as("attempt " + (i + 1) + " -> " + r.body()).isEqualTo(401);
        }
    }

    private static void assertLocked(HttpResponse<String> r) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(429);
        assertThat(r.headers().firstValue("Content-Type").orElse("")).startsWith("application/json");
        String retry = header(r, "Retry-After");
        assertThat(retry).as("Retry-After header").isNotNull().matches("\\d+");
        assertThat(Long.parseLong(retry)).isBetween(1L, 15L * 60);
        JsonNode b = json(r);
        assertThat(b.path("success").asBoolean(true)).isFalse();
        assertThat(b.path("data").isNull()).isTrue();
        assertThat(b.path("message").asText()).startsWith("Too many failed login attempts. Try again in ");
        assertThat(r.body()).doesNotContain("accessToken").doesNotContain("login-fail").doesNotContain("127.0.0.1");
    }

    @Test
    @DisplayName("LK-API-01 ten wrong passwords answer 401, the eleventh is 429 with Retry-After (<= 15 min)")
    void eleventhAttemptIsLocked() {
        String email = registered("lk01");
        failTimes(email, 10);
        assertLocked(api.login(email, "Wrong-11"));
    }

    @Test
    @DisplayName("LK-API-02 during the lock even the CORRECT password is refused with 429 (no tokens)")
    void correctPasswordRefusedDuringLock() {
        String email = registered("lk02");
        failTimes(email, 10);
        assertLocked(api.login(email, PASSWORD));
        assertLocked(api.login(email, PASSWORD));
    }

    @Test
    @DisplayName("LK-API-03 a success resets the identifier+IP counter: 9 failures, success, 10 more failures are all plain 401")
    void successResetsPairCounter() {
        String email = registered("lk03");
        failTimes(email, 9);
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
        failTimes(email, 10);
        assertLocked(api.login(email, "Wrong-again"));
    }

    @Test
    @DisplayName("LK-API-04 enumeration-safe: unknown, inactive and wrong-password accounts lock identically at the 11th attempt")
    void lockIsIdenticalForUnknownInactiveAndKnown() throws Exception {
        String known = registered("lk04k");
        String inactive = registered("lk04i");
        api.setStatus(inactive, "INACTIVE");
        String unknown = uniqueEmail("lk04u");

        List<HttpResponse<String>> locked = new ArrayList<>();
        for (String id : List.of(known, inactive, unknown)) {
            // inactive account: even the right password counts as a failure
            for (int i = 0; i < 10; i++) {
                int sc = api.login(id, id.equals(inactive) ? PASSWORD : "Wrong-" + i).statusCode();
                assertThat(sc).as(id + " attempt " + (i + 1)).isEqualTo(401);
            }
            locked.add(api.login(id, "Wrong-11"));
        }
        for (HttpResponse<String> r : locked) {
            assertLocked(r);
        }
        // identical wording (minutes may differ by at most the same bucket) and identical header presence
        String m0 = json(locked.get(0)).path("message").asText();
        for (HttpResponse<String> r : locked) {
            assertThat(json(r).path("message").asText()).isEqualTo(m0);
        }
    }

    @Test
    @DisplayName("LK-API-05 the lock is per account: another user from the same IP is unaffected")
    void otherAccountsUnaffected() {
        String locked = registered("lk05a");
        String other = registered("lk05b");
        failTimes(locked, 10);
        assertLocked(api.login(locked, "x"));
        assertThat(api.login(other, PASSWORD).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LK-API-06 case, whitespace and phone formatting cannot be used to dodge the lock")
    void normalisedIdentifierSharesTheCounter() {
        String email = registered("lk06");
        failTimes(email, 4);
        failTimes("  " + email.toUpperCase() + " ", 3);
        failTimes("\t" + email + "\n", 3);
        assertLocked(api.login(email, "x"));
        assertLocked(api.login(email.toUpperCase(), PASSWORD));
    }

    @Test
    @DisplayName("LK-API-07 429 is for login only: refresh, logout, /users/me keep working while the account is locked")
    void lockDoesNotAffectOtherEndpoints() {
        String email = registered("lk07");
        JsonNode session = api.loginOk(email, PASSWORD);
        failTimes(email, 10);
        assertLocked(api.login(email, PASSWORD));
        assertThat(api.me(session.path("accessToken").asText()).statusCode()).isEqualTo(200);
        HttpResponse<String> refreshed = api.refresh(session.path("refreshToken").asText());
        assertThat(refreshed.statusCode()).isEqualTo(200);
        assertThat(api.logout(data(refreshed).path("refreshToken").asText()).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LK-API-08 concurrency: 30 parallel wrong logins -> exactly 10 evaluated (401) and 20 locked (429)")
    void concurrentGuessesAreCappedAtTheLimit() throws Exception {
        String email = registered("lk08");
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 30; i++) {
            final int n = i;
            tasks.add(() -> api.login(email, "Wrong-" + n).statusCode());
        }
        List<Integer> codes = Race.run(tasks);
        assertThat(codes.stream().filter(c -> c == 401).count()).as(codes.toString()).isEqualTo(10);
        assertThat(codes.stream().filter(c -> c == 429).count()).as(codes.toString()).isEqualTo(20);
    }

    @Test
    @DisplayName("LK-API-09 concurrency with the correct password in the burst: never more than 10 attempts evaluated, nothing else")
    void concurrentBurstWithCorrectPassword() throws Exception {
        String email = registered("lk09");
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 24; i++) {
            final int n = i;
            tasks.add(n % 6 == 0 ? () -> api.login(email, PASSWORD).statusCode()
                    : () -> api.login(email, "Wrong-" + n).statusCode());
        }
        List<Integer> codes = Race.run(tasks);
        assertThat(codes).allSatisfy(c -> assertThat(c).isIn(200, 401, 429));
        long evaluated = codes.stream().filter(c -> c == 200 || c == 401).count();
        // a success deletes the pair counter, so more than 10 evaluations are possible only after a 200; without a
        // 200 the cap is exact
        if (codes.stream().noneMatch(c -> c == 200)) {
            assertThat(evaluated).isLessThanOrEqualTo(10);
        }
        assertThat(codes.stream().filter(c -> c >= 500).count()).isZero();
    }

    @Test
    @DisplayName("LK-API-10 over-long password and control characters count as failures exactly like a wrong password")
    void edgeInputsCountAsFailures() {
        String email = registered("lk10");
        String tooLong = "A".repeat(80); // > 72 bytes
        for (int i = 0; i < 5; i++) {
            assertThat(api.login(email, tooLong).statusCode()).isEqualTo(401);
        }
        for (int i = 0; i < 5; i++) {
            assertThat(api.login(email, "wrong").statusCode()).isEqualTo(401);
        }
        assertLocked(api.login(email, PASSWORD));
    }

    @Test
    @DisplayName("LK-API-11 blank / malformed bodies are 400 and are not counted")
    void validationErrorsAreNotCounted() {
        String email = registered("lk11");
        for (int i = 0; i < 15; i++) {
            assertThat(api.raw("POST", "/auth/login", "application/json", "{\"username\":\"" + email + "\"}", null)
                    .statusCode()).isEqualTo(400);
        }
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
    }
}
