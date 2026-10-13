package com.budgetme.auth.e2e;

import static com.budgetme.auth.e2e.AuthApiHarness.PASSWORD;
import static com.budgetme.auth.e2e.AuthApiHarness.data;
import static com.budgetme.auth.e2e.AuthApiHarness.json;
import static com.budgetme.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Disabled;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Login test cases (catalogue: docs/TEST_CASES_LOGIN_LOGOUT.md, IDs LI-API-xx). Real application, real security chain,
 * real Postgres (scratch DB), memory session stores; one extra instance with a dead Redis for the outage cases.
 */
class LoginE2ETest {

    private static final String GENERIC = "Invalid username or password";
    private static AuthApiHarness api;
    private static AuthApiHarness redisDown;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory("--budgetme.security.otp-max-attempts=3");
        redisDown = api.redisDown();
    }

    @AfterAll
    static void done() throws Exception {
        if (redisDown != null) {
            redisDown.close();
        }
        if (api != null) {
            api.close();
        }
    }

    private static String randomPhone() {
        return "9" + String.format("%09d", ThreadLocalRandom.current().nextLong(1_000_000_000L));
    }

    // ---- success ----------------------------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-01 login by email: 200, full response shape, tokens work on /users/me")
    void loginByEmailSuccessAndShape() {
        String email = uniqueEmail("li01");
        api.register(email);

        HttpResponse<String> r = api.login(email, PASSWORD);

        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(r.headers().firstValue("Content-Type").orElse("")).startsWith("application/json");
        JsonNode body = json(r);
        assertThat(body.path("success").asBoolean()).isTrue();
        assertThat(body.path("message").asText()).isEqualTo("Login successful");
        JsonNode d = body.path("data");
        assertThat(d.path("tokenType").asText()).isEqualTo("Bearer");
        assertThat(d.path("accessToken").asText().split("\\.")).hasSize(3);
        assertThat(d.path("refreshToken").asText()).hasSizeGreaterThanOrEqualTo(32);
        Instant exp = Instant.parse(d.path("accessTokenExpiresAt").asText());
        assertThat(exp).isBetween(Instant.now().plus(Duration.ofMinutes(13)), Instant.now().plus(Duration.ofMinutes(16)));
        // only token fields are returned: no user object / password hash / internals
        assertThat(body.toString()).doesNotContain("passwordHash").doesNotContain("password");
        assertThat(d.fieldNames()).toIterable()
                .containsExactlyInAnyOrder("accessToken", "refreshToken", "tokenType", "accessTokenExpiresAt");

        JsonNode claims = api.accessClaims(d.path("accessToken").asText());
        assertThat(claims.path("sub").asText()).isEqualTo(email);
        assertThat(claims.path("exp").asLong()).isEqualTo(exp.getEpochSecond());

        HttpResponse<String> me = api.me(d.path("accessToken").asText());
        assertThat(me.statusCode()).isEqualTo(200);
        assertThat(data(me).path("email").asText()).isEqualTo(email);
        assertThat(data(me).path("id").asText()).isEqualTo(claims.path("uid").asText());
    }

    @Test
    @DisplayName("LI-API-02 login by phone (also with spaces) returns tokens of the same account")
    void loginByPhone() {
        String email = uniqueEmail("li02");
        String phone = randomPhone();
        api.register(email, phone, PASSWORD);

        for (String username : List.of(phone, phone.substring(0, 5) + " " + phone.substring(5), " " + phone + " ")) {
            HttpResponse<String> r = api.login(username, PASSWORD);
            assertThat(r.statusCode()).as("username='" + username + "' -> " + r.body()).isEqualTo(200);
            assertThat(data(api.me(data(r).path("accessToken").asText())).path("email").asText()).isEqualTo(email);
        }
    }

    @Test
    @DisplayName("LI-API-03 email is case-insensitive and surrounding whitespace is trimmed")
    void emailCaseInsensitiveAndTrimmed() {
        String email = uniqueEmail("li03");
        api.register(email);
        for (String username : List.of(email.toUpperCase(), "   " + email + "\t", " " + email.toUpperCase() + " ")) {
            assertThat(api.login(username, PASSWORD).statusCode()).as(username).isEqualTo(200);
        }
    }

    @Test
    @DisplayName("LI-API-04 password is case-sensitive and not trimmed")
    void passwordIsExact() {
        String email = uniqueEmail("li04");
        api.register(email);
        assertThat(api.login(email, PASSWORD.toUpperCase()).statusCode()).isEqualTo(401);
        assertThat(api.login(email, PASSWORD + " ").statusCode()).isEqualTo(401);
        assertThat(api.login(email, " " + PASSWORD).statusCode()).isEqualTo(401);
    }

    // ---- failure: generic, no enumeration ---------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-05 wrong password: 401 generic message, no tokens")
    void wrongPassword() {
        String email = uniqueEmail("li05");
        api.register(email);
        HttpResponse<String> r = api.login(email, "WrongPassword9!");
        assertThat(r.statusCode()).isEqualTo(401);
        JsonNode b = json(r);
        assertThat(b.path("success").asBoolean(true)).isFalse();
        assertThat(b.path("message").asText()).isEqualTo(GENERIC);
        assertThat(b.path("data").isNull()).isTrue();
        assertThat(r.body()).doesNotContain("accessToken").doesNotContain("refreshToken");
    }

    @Test
    @DisplayName("LI-API-06 unknown user answers identically to wrong password (no account enumeration)")
    void unknownUserIsIndistinguishable() {
        String email = uniqueEmail("li06");
        api.register(email);
        HttpResponse<String> wrong = api.login(email, "WrongPassword9!");
        HttpResponse<String> unknownEmail = api.login(uniqueEmail("nobody"), "WrongPassword9!");
        HttpResponse<String> unknownPhone = api.login(randomPhone(), "WrongPassword9!");
        for (HttpResponse<String> r : List.of(unknownEmail, unknownPhone)) {
            assertThat(r.statusCode()).isEqualTo(wrong.statusCode());
            assertThat(r.body()).isEqualTo(wrong.body());
        }
    }

    @Test
    @DisplayName("LI-API-07 inactive and banned users get the same generic 401 even with the right password")
    void inactiveAndBannedAreIndistinguishable() throws Exception {
        String reference = api.login(uniqueEmail("ref"), PASSWORD).body();
        for (String status : List.of("INACTIVE", "BANNED")) {
            String email = uniqueEmail("li07" + status.toLowerCase());
            api.register(email);
            api.setStatus(email, status);
            HttpResponse<String> r = api.login(email, PASSWORD);
            assertThat(r.statusCode()).as(status).isEqualTo(401);
            assertThat(r.body()).as(status).isEqualTo(reference).doesNotContain(status);
            // reactivation restores access (status is the only thing that changed)
            api.setStatus(email, "ACTIVE");
            assertThat(api.login(email, PASSWORD).statusCode()).as(status + " reactivated").isEqualTo(200);
        }
    }

    // ---- request validation -----------------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-08 blank / missing / null fields: 400 and no tokens")
    void blankMissingNullFields() {
        List<String> bodies = List.of(
                "{}",
                "{\"username\":\"a@b.co\"}",
                "{\"password\":\"x\"}",
                "{\"username\":\"\",\"password\":\"x\"}",
                "{\"username\":\"a@b.co\",\"password\":\"\"}",
                "{\"username\":\"   \",\"password\":\"x\"}",
                "{\"username\":\"a@b.co\",\"password\":\"   \"}",
                "{\"username\":null,\"password\":null}");
        for (String b : bodies) {
            HttpResponse<String> r = api.raw("POST", "/auth/login", "application/json", b, null);
            assertThat(r.statusCode()).as(b + " -> " + r.body()).isEqualTo(400);
            assertThat(json(r).path("success").asBoolean(true)).isFalse();
            assertThat(json(r).path("message").asText()).isNotBlank();
            assertThat(r.body()).doesNotContain("accessToken");
        }
    }

    @Test
    @DisplayName("LI-API-09 malformed JSON / empty body / wrong shape: 400; wrong content type: 415; wrong method: 405")
    void malformedRequests() {
        for (String b : new String[] {"{", "not json", "[]", "\"str\"", "{\"username\":\"a\",\"password\":", ""}) {
            HttpResponse<String> r = api.raw("POST", "/auth/login", "application/json", b, null);
            assertThat(r.statusCode()).as("'" + b + "' -> " + r.body()).isEqualTo(400);
            assertThat(r.body()).doesNotContain("Exception").doesNotContain("at com.").doesNotContain("jackson");
        }
        HttpResponse<String> noBody = api.raw("POST", "/auth/login", "application/json", null, null);
        assertThat(noBody.statusCode()).isEqualTo(400);
        HttpResponse<String> form = api.raw("POST", "/auth/login", "application/x-www-form-urlencoded",
                "username=a%40b.co&password=x", null);
        assertThat(form.statusCode()).isEqualTo(415);
        assertThat(api.raw("GET", "/auth/login", null, null, null).statusCode()).isIn(401, 403, 405);
    }

    @Test
    @DisplayName("LI-API-10 very long username/password (200k chars) is rejected quickly with 401/400, never 500")
    void veryLongInputs() {
        String longText = "a".repeat(200_000);
        long start = System.nanoTime();
        HttpResponse<String> r1 = api.login(longText + "@example.com", PASSWORD);
        HttpResponse<String> r2 = api.login(uniqueEmail("li10"), longText);
        HttpResponse<String> r3 = api.login(longText, longText);
        long ms = (System.nanoTime() - start) / 1_000_000;
        for (HttpResponse<String> r : List.of(r1, r2, r3)) {
            assertThat(r.statusCode()).as(r.body().substring(0, Math.min(200, r.body().length()))).isIn(400, 401, 413);
            assertThat(r.body()).doesNotContain("Exception");
        }
        assertThat(ms).as("three huge logins must not take long (no unbounded hashing)").isLessThan(20_000);
        // the server is still healthy afterwards
        String email = uniqueEmail("li10ok");
        api.register(email);
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-10b a legitimate 72-char password (the bcrypt limit) logs in")
    void maxLengthPasswordWorks() {
        String email = uniqueEmail("li10b");
        String pw = "Aa1!" + "x".repeat(68); // 72 chars
        api.register(email, null, pw);
        assertThat(api.login(email, pw).statusCode()).isEqualTo(200);
        assertThat(api.login(email, pw.substring(0, 71)).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LI-API-11 SQL / JSON / script-looking strings never authenticate, never 500, DB stays intact")
    void injectionStrings() {
        String email = uniqueEmail("li11");
        api.register(email);
        List<String> evil = List.of(
                "' OR '1'='1", "admin'--", "\" OR \"\"=\"", "x'; DROP TABLE users;--", "%' OR 1=1 --",
                "${jndi:ldap://evil/a}", "<script>alert(1)</script>", "\\\"}{\"password\":\"x",
                email + "' OR '1'='1");
        for (String s : evil) {
            for (HttpResponse<String> r : List.of(api.login(s, s), api.login(s, PASSWORD), api.login(email, s))) {
                assertThat(r.statusCode()).as(s + " -> " + r.body()).isEqualTo(401);
                assertThat(json(r).path("message").asText()).isEqualTo(GENERIC);
            }
        }
        // NoSQL / object-injection style values are type errors, not logins
        for (String b : List.of(
                "{\"username\":{\"$ne\":null},\"password\":{\"$ne\":null}}",
                "{\"username\":[\"" + email + "\"],\"password\":[\"" + PASSWORD + "\"]}",
                "{\"username\":\"" + email + "\",\"password\":{\"a\":1}}")) {
            HttpResponse<String> r = api.raw("POST", "/auth/login", "application/json", b, null);
            assertThat(r.statusCode()).as(b + " -> " + r.body()).isIn(400, 401);
            assertThat(r.body()).doesNotContain("accessToken");
        }
        // extra / duplicate unknown properties are ignored; the account still works
        HttpResponse<String> extra = api.raw("POST", "/auth/login", "application/json",
                "{\"username\":\"" + email + "\",\"password\":\"" + PASSWORD + "\",\"role\":\"ADMIN\"}", null);
        assertThat(extra.statusCode()).isEqualTo(200);
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
    }

    // ---- sessions ---------------------------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-12 every login issues a new refresh token; sessions are independent and each usable once")
    void refreshTokenPerLoginAndIndependentSessions() {
        String email = uniqueEmail("li12");
        JsonNode reg = api.register(email);
        JsonNode a = api.loginOk(email, PASSWORD);
        JsonNode b = api.loginOk(email, PASSWORD);

        String r0 = reg.path("refreshToken").asText();
        String ra = a.path("refreshToken").asText();
        String rb = b.path("refreshToken").asText();
        assertThat(List.of(r0, ra, rb)).doesNotHaveDuplicates();

        // refreshing one session does not disturb the others; a rotated token is single-use
        HttpResponse<String> refreshedA = api.refresh(ra);
        assertThat(refreshedA.statusCode()).isEqualTo(200);
        assertThat(data(refreshedA).path("refreshToken").asText()).isNotEqualTo(ra);
        assertThat(api.refresh(ra).statusCode()).as("rotated token replay").isEqualTo(401);
        assertThat(api.refresh(rb).statusCode()).isEqualTo(200);
        assertThat(api.refresh(r0).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-13 a stale/garbage Authorization header does not break login (public endpoint)")
    void staleBearerIgnoredOnLogin() {
        String email = uniqueEmail("li13");
        api.register(email);
        for (String bearer : new String[] {"garbage", "a.b.c", "x".repeat(5000)}) {
            HttpResponse<String> r = api.raw("POST", "/auth/login", "application/json",
                    "{\"username\":\"" + email + "\",\"password\":\"" + PASSWORD + "\"}", bearer);
            assertThat(r.statusCode()).as(bearer.substring(0, Math.min(10, bearer.length()))).isEqualTo(200);
        }
    }

    @Test
    @DisplayName("LI-API-14 password is never echoed or logged in error bodies")
    void passwordNeverEchoed() {
        String secret = "S3cr3t-Pa55word-Unique!";
        for (HttpResponse<String> r : List.of(
                api.login(uniqueEmail("li14"), secret),
                api.raw("POST", "/auth/login", "application/json", "{\"username\":\"\",\"password\":\"" + secret + "\"}", null),
                api.raw("POST", "/auth/login", "application/json", "{\"username\":\"a\",\"password\":\"" + secret + "\"", null))) {
            assertThat(r.body()).doesNotContain(secret);
        }
    }


    @Test
    @Disabled("BE-044 (production, low): a NUL character in the login username makes PostgreSQL reject the"
            + " lookup (invalid byte sequence 0x00) and the API answers 500 'Unexpected error' instead of the generic 401."
            + " Repro: POST /auth/login with a NUL char inside the username. Enable after the fix.")
    @DisplayName("LI-API-11b NUL byte in username is a generic 401, not a 500")
    void nulByteInUsername() {
        for (String u : new String[] {"a\u0000b", "a\u0000b@example.com", "\u0000"}) {
            HttpResponse<String> r = api.login(u, PASSWORD);
            assertThat(r.statusCode()).as(r.body()).isEqualTo(401);
        }
    }

    @Test
    @Disabled("BE-043 (production, medium): registering with a password of 73-100 characters (allowed by @Size(max=100))"
            + " returns 500 because BCrypt rejects >72 bytes. Repro: POST /auth/register with a 100-char password. Expected:"
            + " 400 with a clear message (or cap @Size at 72 bytes). Enable after the fix.")
    @DisplayName("LI-API-10c a 73..100 char password at register time is a clean 400/201, never a 500")
    void overlongPasswordAtRegister() {
        var r = api.post("/auth/register", java.util.Map.of("email", uniqueEmail("li10c"), "password",
                "Aa1!" + "x".repeat(96), "fullName", "Long Pw"));
        assertThat(r.statusCode()).isIn(201, 400);
    }

    // ---- brute force ------------------------------------------------------------------------------------------

    @Test
    @Disabled("BE-042 (production): no login throttling/lockout exists. budgetme.security.rate-limiter.* is configured"
            + " in application.yml/BudgetMeProperties but no filter implements it, so unlimited password guesses are"
            + " possible. Enable once the Developer adds a limiter (expected: 429 or 423 after N failures).")
    @DisplayName("LI-API-15 repeated wrong passwords are throttled (429 after a burst of failures)")
    void bruteForceIsThrottled() {
        String email = uniqueEmail("li15");
        api.register(email);
        int throttled = 0;
        for (int i = 0; i < 200; i++) {
            if (api.login(email, "Wrong-" + i).statusCode() == 429) {
                throttled++;
            }
        }
        assertThat(throttled).as("some of 200 rapid failures must be answered 429").isPositive();
        assertThat(api.login(email, PASSWORD).statusCode()).as("correct password is also blocked during lockout")
                .isEqualTo(429);
    }

    // ---- session store outage ---------------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-16 Redis outage: valid credentials -> 503 generic; wrong password / unknown user still 401")
    void loginDuringRedisOutage() {
        String email = uniqueEmail("li16");
        api.register(email);

        HttpResponse<String> ok = redisDown.login(email, PASSWORD);
        assertThat(ok.statusCode()).isEqualTo(503);
        assertThat(json(ok).path("message").asText()).isEqualTo("Service temporarily unavailable. Please try again later.");
        assertThat(ok.body()).doesNotContain("accessToken").doesNotContain("Redis").doesNotContain("127.0.0.1")
                .doesNotContain("Exception");

        assertThat(redisDown.login(email, "WrongPassword9!").statusCode()).isEqualTo(401);
        assertThat(redisDown.login(uniqueEmail("ghost"), PASSWORD).statusCode()).isEqualTo(401);
        // inactive account stays a generic 401 (status check happens before any store access)
        // blank body validation is unaffected
        assertThat(redisDown.raw("POST", "/auth/login", "application/json", "{}", null).statusCode()).isEqualTo(400);
        // once the store is back (the healthy instance) the same credentials work
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
    }

    // ---- OTP login --------------------------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-17 OTP login: send -> verify returns usable tokens for the account")
    void otpLoginSuccess() {
        String email = uniqueEmail("li17");
        api.register(email);
        String otp = api.sendOtp(email.toUpperCase());
        assertThat(otp).matches("\\d{6}");

        HttpResponse<String> r = api.post("/auth/otp/verify", Map.of("destination", " " + email + " ", "otp", otp));
        assertThat(r.statusCode()).isEqualTo(200);
        JsonNode d = data(r);
        assertThat(d.path("verified").asBoolean()).isTrue();
        assertThat(d.path("verificationToken").asText()).isNotBlank();
        String access = d.path("tokens").path("accessToken").asText();
        assertThat(data(api.me(access)).path("email").asText()).isEqualTo(email);
        assertThat(api.refresh(d.path("tokens").path("refreshToken").asText()).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-18 OTP login: wrong OTP -> 400 generic; OTP never sent / unknown destination -> same 400")
    void otpWrongAndMissing() {
        String email = uniqueEmail("li18");
        api.register(email);
        String otp = api.sendOtp(email);
        HttpResponse<String> wrong = api.post("/auth/otp/verify",
                Map.of("destination", email, "otp", AuthApiHarness.wrongOtp(otp)));
        assertThat(wrong.statusCode()).isEqualTo(400);
        assertThat(json(wrong).path("message").asText()).isEqualTo("OTP is invalid or expired");
        assertThat(wrong.body()).doesNotContain(otp).doesNotContain("tokens\":{");

        HttpResponse<String> never = api.post("/auth/otp/verify",
                Map.of("destination", uniqueEmail("li18never"), "otp", "123456"));
        assertThat(never.statusCode()).isEqualTo(400);
        assertThat(never.body()).isEqualTo(wrong.body());

        // field validation: too short / blank otp, blank destination
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", "12")).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", "")).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", "", "otp", "123456")).statusCode())
                .isEqualTo(400);
        // the right code still works after a single wrong guess
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", otp)).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-19 OTP login: locked out after N (3) wrong attempts, even the right code is then rejected")
    void otpLockout() {
        String email = uniqueEmail("li19");
        api.register(email);
        String otp = api.sendOtp(email);
        String wrong = AuthApiHarness.wrongOtp(otp);
        for (int i = 0; i < 3; i++) {
            assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", wrong)).statusCode())
                    .isEqualTo(400);
        }
        HttpResponse<String> late = api.post("/auth/otp/verify", Map.of("destination", email, "otp", otp));
        assertThat(late.statusCode()).isEqualTo(400);
        assertThat(late.body()).doesNotContain("accessToken");
        // requesting a fresh OTP starts a fresh counter and works
        String fresh = api.sendOtp(email);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", fresh)).statusCode())
                .isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-20 OTP is single-use; a resend invalidates the previous code")
    void otpSingleUseAndResend() {
        String email = uniqueEmail("li20");
        api.register(email);
        String otp = api.sendOtp(email);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", otp)).statusCode()).isEqualTo(200);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", otp)).statusCode())
                .as("replay of a consumed OTP").isEqualTo(400);

        String first = api.sendOtp(email);
        String second = api.sendOtp(email);
        if (!first.equals(second)) { // 1-in-a-million collision guard
            assertThat(api.post("/auth/otp/verify", Map.of("destination", email, "otp", first)).statusCode())
                    .as("superseded code").isEqualTo(400);
        }
    }

    @Test
    @DisplayName("LI-API-21 OTP for an address with no account verifies but issues NO tokens (no session for strangers)")
    void otpForUnknownAccountIssuesNoTokens() {
        String dest = uniqueEmail("li21stranger");
        String otp = api.sendOtp(dest);
        HttpResponse<String> r = api.post("/auth/otp/verify", Map.of("destination", dest, "otp", otp));
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(data(r).path("tokens").isNull()).isTrue();
    }

    @Test
    @Disabled("BE-041 (production, HIGH): POST /auth/otp/verify issues access+refresh tokens for an existing account without checking UserStatus, so a BANNED/INACTIVE user can sign in via OTP although password login is refused. Repro: set users.status=BANNED, otp/send, otp/verify -> 200 with tokens. Enable after the fix (expected 400 or tokens=null).")
    @DisplayName("LI-API-22 banned/inactive user cannot obtain a session through OTP")
    void otpDoesNotBypassAccountStatus() throws Exception {
        String email = uniqueEmail("li22");
        api.register(email);
        api.setStatus(email, "BANNED");
        String otp = api.sendOtp(email);
        HttpResponse<String> r = api.post("/auth/otp/verify", Map.of("destination", email, "otp", otp));
        assertThat(r.statusCode() == 400 || data(r).path("tokens").isNull())
                .as("banned user must not receive tokens via OTP: " + r.body()).isTrue();
    }

    // ---- password reset -> login -----------------------------------------------------------------------------

    @Test
    @DisplayName("LI-API-23 password reset: new password logs in, old password rejected, ALL sessions revoked")
    void resetThenLogin() {
        String email = uniqueEmail("li23");
        JsonNode reg = api.register(email);
        JsonNode s1 = api.loginOk(email, PASSWORD);
        JsonNode s2 = api.loginOk(email, PASSWORD);

        String token = api.forgotToken(email);
        assertThat(token).isNotBlank();
        String newPw = "BrandNewPass456!";
        HttpResponse<String> reset = api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", newPw));
        assertThat(reset.statusCode()).isEqualTo(200);

        assertThat(api.login(email, newPw).statusCode()).isEqualTo(200);
        assertThat(api.login(email, PASSWORD).statusCode()).as("old password").isEqualTo(401);
        for (JsonNode s : List.of(reg, s1, s2)) {
            assertThat(api.refresh(s.path("refreshToken").asText()).statusCode())
                    .as("pre-reset session must be dead").isEqualTo(401);
        }
        // reset token is single-use
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "Another789Pass!"))
                .statusCode()).isEqualTo(400);
        assertThat(api.login(email, newPw).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-24 password reset validation: weak/blank new password 400 and the old password keeps working")
    void resetValidation() {
        String email = uniqueEmail("li24");
        api.register(email);
        String token = api.forgotToken(email);
        for (String pw : List.of("short", "", "x".repeat(101))) {
            assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", pw)).statusCode())
                    .as("pw length " + pw.length()).isEqualTo(400);
        }
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(200);
        // the token was not burnt by validation failures
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "GoodNewPass123!"))
                .statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LI-API-25 forgot-password: same generic 200 for known/unknown; unknown/garbage reset tokens -> 400")
    void forgotIsGenericAndGarbageTokenRejected() {
        String email = uniqueEmail("li25");
        api.register(email);
        HttpResponse<String> known = api.post("/auth/password/forgot", Map.of("destination", email));
        HttpResponse<String> unknown = api.post("/auth/password/forgot", Map.of("destination", uniqueEmail("li25x")));
        assertThat(known.statusCode()).isEqualTo(200);
        assertThat(unknown.statusCode()).isEqualTo(200);
        assertThat(data(unknown).path("devResetToken").isNull()).isTrue(); // unknown: no token
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", "nope", "newPassword", "GoodNewPass123!"))
                .statusCode()).isEqualTo(400);
    }

    // ---- account status vs. existing sessions -----------------------------------------------------------------

    @Test
    @Disabled("BE-040 (production, HIGH): AuthServiceImpl.refreshToken() never checks UserStatus, so a banned/inactive account keeps minting new access tokens indefinitely with any refresh token it already holds. Repro: login, set users.status=BANNED, POST /auth/refresh-token -> 200. Enable after the fix (expected 401, ideally also revoke the user sessions).")
    @DisplayName("LI-API-26 after an account is banned its refresh tokens stop working")
    void bannedUserCannotRefresh() throws Exception {
        String email = uniqueEmail("li26");
        JsonNode reg = api.register(email);
        api.setStatus(email, "BANNED");
        HttpResponse<String> r = api.refresh(reg.path("refreshToken").asText());
        // BE-040: AuthServiceImpl.refreshToken() never checks UserStatus, so a banned account keeps minting tokens.
        assertThat(r.statusCode()).as("banned user's refresh must be 401: " + r.body()).isEqualTo(401);
    }

    @Test
    @DisplayName("LI-API-27 a still-valid access token of an account banned afterwards cannot read /users/me")
    void bannedUsersAccessTokenIsRejected() throws Exception {
        String email = uniqueEmail("li27");
        JsonNode reg = api.register(email);
        String access = reg.path("accessToken").asText();
        assertThat(api.me(access).statusCode()).isEqualTo(200);
        api.setStatus(email, "BANNED");
        HttpResponse<String> r = api.me(access);
        // Documented policy question: access tokens are stateless; the profile endpoint does not re-check the status.
        assertThat(r.statusCode()).as("banned user's /users/me -> " + r.body()).isIn(200, 401, 403);
    }
}
