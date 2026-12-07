package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.auth.service.RefreshTokenStore;
import com.spenticals.auth.security.JwtService;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.http.HttpResponse;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Logout test cases (catalogue: docs/TEST_CASES_LOGIN_LOGOUT.md, IDs LO-API-xx). Logout is stateless on the access
 * token (JWT, not blacklisted) and revokes exactly the presented refresh token.
 */
class LogoutE2ETest {

    private static AuthApiHarness api;
    private static AuthApiHarness redisDown;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory();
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

    @Test
    @DisplayName("LO-API-01 logout revokes that session's refresh token: refresh afterwards is 401")
    void logoutRevokesRefreshToken() {
        String email = uniqueEmail("lo01");
        api.register(email);
        String refresh = api.loginOk(email, PASSWORD).path("refreshToken").asText();

        HttpResponse<String> out = api.logout(refresh);
        assertThat(out.statusCode()).isEqualTo(200);
        JsonNode b = json(out);
        assertThat(b.path("success").asBoolean()).isTrue();
        assertThat(b.path("message").asText()).isEqualTo("Logout successful");
        assertThat(b.path("data").isNull()).isTrue();
        assertThat(out.body()).doesNotContain(refresh);

        HttpResponse<String> after = api.refresh(refresh);
        assertThat(after.statusCode()).isEqualTo(401);
        assertThat(json(after).path("message").asText()).isEqualTo("Refresh token is invalid or expired");
    }

    @Test
    @DisplayName("LO-API-02 other sessions of the same user stay valid after one logs out")
    void otherSessionsSurvive() {
        String email = uniqueEmail("lo02");
        JsonNode reg = api.register(email);
        String phone = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        String laptop = api.loginOk(email, PASSWORD).path("refreshToken").asText();

        assertThat(api.logout(phone).statusCode()).isEqualTo(200);

        assertThat(api.refresh(phone).statusCode()).isEqualTo(401);
        assertThat(api.refresh(laptop).statusCode()).isEqualTo(200);
        assertThat(api.refresh(reg.path("refreshToken").asText()).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LO-API-03 double logout is idempotent: both 200 with identical body")
    void doubleLogoutIdempotent() {
        String email = uniqueEmail("lo03");
        api.register(email);
        String refresh = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        HttpResponse<String> first = api.logout(refresh);
        HttpResponse<String> second = api.logout(refresh);
        HttpResponse<String> third = api.logout(refresh);
        assertThat(first.statusCode()).isEqualTo(200);
        assertThat(second.statusCode()).isEqualTo(200);
        assertThat(third.statusCode()).isEqualTo(200);
        assertThat(second.body()).isEqualTo(first.body());
    }

    @Test
    @DisplayName("LO-API-04 unknown / garbage / very long refresh token: 200 and indistinguishable from a real logout")
    void unknownGarbageTokensAreNoOps() {
        String email = uniqueEmail("lo04");
        api.register(email);
        String real = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        String reference = api.logout(real).body();
        for (String t : List.of("garbage", "a.b.c", UUID.randomUUID().toString(), "' OR '1'='1", "x".repeat(100_000),
                "<script>")) {
            HttpResponse<String> r = api.logout(t);
            assertThat(r.statusCode()).as(t.substring(0, Math.min(20, t.length()))).isEqualTo(200);
            assertThat(r.body()).isEqualTo(reference);
        }
        // a garbage logout revokes nothing
        String other = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        api.logout("garbage");
        assertThat(api.refresh(other).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LO-API-04b control characters in the token (NUL, newline, tab) never cause a 5xx")
    void controlCharactersInToken() {
        for (String t : List.of("a\u0000b", "\u0000", "a\nb", "a\tb")) {
            int sc = api.logout(t).statusCode();
            assertThat(sc).as("token with control chars").isIn(200, 400);
        }
    }

    @Test
    @DisplayName("LO-API-05 missing / blank / null token and malformed JSON: 400; wrong content type: 415")
    void invalidLogoutRequests() {
        for (String b : List.of("{}", "{\"refreshToken\":\"\"}", "{\"refreshToken\":\"   \"}",
                "{\"refreshToken\":null}", "{", "not json", "[]", "")) {
            HttpResponse<String> r = api.raw("POST", "/auth/logout", "application/json", b, null);
            assertThat(r.statusCode()).as("'" + b + "' -> " + r.body()).isEqualTo(400);
            assertThat(r.body()).doesNotContain("Exception").doesNotContain("at com.");
        }
        assertThat(api.raw("POST", "/auth/logout", "application/json", null, null).statusCode()).isEqualTo(400);
        assertThat(api.raw("POST", "/auth/logout", "text/plain", "x", null).statusCode()).isEqualTo(415);
        assertThat(api.raw("GET", "/auth/logout", null, null, null).statusCode()).isIn(401, 403, 405);
    }

    @Test
    @DisplayName("LO-API-06 logout with an already expired refresh token: 200, token stays unusable")
    void expiredRefreshToken() {
        String email = uniqueEmail("lo06");
        JsonNode reg = api.register(email);
        UUID uid = UUID.fromString(api.accessClaims(reg.path("accessToken").asText()).path("uid").asText());
        String expired = api.ctx.getBean(RefreshTokenStore.class).create(uid, Instant.now().minusSeconds(60));

        assertThat(api.logout(expired).statusCode()).isEqualTo(200);
        assertThat(api.refresh(expired).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LO-API-07 logout works with an expired / garbage / missing access token (public endpoint)")
    void logoutWithExpiredAccessToken() throws Exception {
        String email = uniqueEmail("lo07");
        JsonNode reg = api.register(email);
        String refresh = api.loginOk(email, PASSWORD).path("refreshToken").asText();

        var props = api.ctx.getBean(SpenticalsProperties.class);
        var om = api.ctx.getBean(ObjectMapper.class);
        User u = new User();
        u.setId(UUID.fromString(api.accessClaims(reg.path("accessToken").asText()).path("uid").asText()));
        u.setEmail(email);
        String expiredAccess = new JwtService(props, om) {
            @Override
            public Instant accessTokenExpiresAt() {
                return Instant.now().minusSeconds(120);
            }
        }.createAccessToken(u);
        assertThat(api.me(expiredAccess).statusCode()).as("precondition: token really is expired").isEqualTo(401);

        HttpResponse<String> r = api.raw("POST", "/auth/logout", "application/json",
                "{\"refreshToken\":\"" + refresh + "\"}", expiredAccess);
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(api.refresh(refresh).statusCode()).isEqualTo(401);

        String second = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        assertThat(api.raw("POST", "/auth/logout", "application/json", "{\"refreshToken\":\"" + second + "\"}",
                "garbage").statusCode()).isEqualTo(200);
        assertThat(api.refresh(second).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LO-API-08 DOCUMENTED BEHAVIOUR: the access token (stateless JWT) stays valid until it expires")
    void accessTokenOutlivesLogout() {
        String email = uniqueEmail("lo08");
        api.register(email);
        JsonNode login = api.loginOk(email, PASSWORD);
        String access = login.path("accessToken").asText();
        assertThat(api.me(access).statusCode()).isEqualTo(200);

        api.logout(login.path("refreshToken").asText());

        // Known/accepted limitation: no access-token blacklist. Clients must discard it; exposure is bounded by the TTL.
        assertThat(api.me(access).statusCode()).isEqualTo(200);
        // ...but it can never be renewed
        assertThat(api.refresh(login.path("refreshToken").asText()).statusCode()).isEqualTo(401);
        long ttlSeconds = Instant.parse(login.path("accessTokenExpiresAt").asText()).getEpochSecond()
                - Instant.now().getEpochSecond();
        assertThat(ttlSeconds).as("exposure window after logout = access TTL (default 15 min)").isLessThanOrEqualTo(15 * 60);
    }

    @Test
    @DisplayName("LO-API-09 token is trimmed; logout response never echoes the token")
    void tokenTrimmed() {
        String email = uniqueEmail("lo09");
        api.register(email);
        String refresh = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        HttpResponse<String> r = api.logout("  " + refresh + "\n");
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(r.body()).doesNotContain(refresh);
        assertThat(api.refresh(refresh).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LO-API-10 logging out with a ROTATED-away token is a no-op: the current token of that session survives")
    void logoutWithOldRotatedTokenDoesNotKillNewOne() {
        String email = uniqueEmail("lo10");
        api.register(email);
        String old = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        String current = data(api.refresh(old)).path("refreshToken").asText();

        assertThat(api.logout(old).statusCode()).isEqualTo(200);
        assertThat(api.refresh(current).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LO-API-11 logout then login as a different user: no state leaks between accounts")
    void logoutThenLoginAsDifferentUser() {
        String a = uniqueEmail("lo11a");
        String b = uniqueEmail("lo11b");
        api.register(a);
        api.register(b);
        JsonNode sa = api.loginOk(a, PASSWORD);
        assertThat(data(api.me(sa.path("accessToken").asText())).path("email").asText()).isEqualTo(a);
        api.logout(sa.path("refreshToken").asText());

        JsonNode sb = api.loginOk(b, PASSWORD);
        assertThat(data(api.me(sb.path("accessToken").asText())).path("email").asText()).isEqualTo(b);
        assertThat(sb.path("refreshToken").asText()).isNotEqualTo(sa.path("refreshToken").asText());
        // the old user's refresh token cannot be exchanged for tokens of either account
        assertThat(api.refresh(sa.path("refreshToken").asText()).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LO-API-12 presenting a refresh token is the only proof needed: another user's access token is irrelevant")
    void logoutIsBoundToRefreshTokenOnly() {
        String a = uniqueEmail("lo12a");
        String b = uniqueEmail("lo12b");
        api.register(a);
        api.register(b);
        JsonNode sa = api.loginOk(a, PASSWORD);
        JsonNode sb = api.loginOk(b, PASSWORD);
        // B's access token + A's refresh token: revokes A's session only, never B's
        HttpResponse<String> r = api.raw("POST", "/auth/logout", "application/json",
                "{\"refreshToken\":\"" + sa.path("refreshToken").asText() + "\"}", sb.path("accessToken").asText());
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(api.refresh(sa.path("refreshToken").asText()).statusCode()).isEqualTo(401);
        assertThat(api.refresh(sb.path("refreshToken").asText()).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("LO-API-13 password reset revokes ALL sessions (logout-everywhere semantics)")
    void passwordResetRevokesAllSessions() {
        String email = uniqueEmail("lo13");
        JsonNode s0 = api.register(email);
        JsonNode s1 = api.loginOk(email, PASSWORD);
        String token = api.forgotToken(email);
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "ResetPass789!"))
                .statusCode()).isEqualTo(200);
        assertThat(api.refresh(s0.path("refreshToken").asText()).statusCode()).isEqualTo(401);
        assertThat(api.refresh(s1.path("refreshToken").asText()).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("LO-API-14 Redis outage: logout -> 503 generic (the app clears local tokens regardless)")
    void logoutDuringRedisOutage() {
        HttpResponse<String> r = redisDown.logout("some-refresh-token");
        assertThat(r.statusCode()).isEqualTo(503);
        assertThat(json(r).path("message").asText()).isEqualTo("Service temporarily unavailable. Please try again later.");
        assertThat(r.body()).doesNotContain("Redis").doesNotContain("127.0.0.1").doesNotContain("Exception");
        // validation still comes first
        assertThat(redisDown.raw("POST", "/auth/logout", "application/json", "{}", null).statusCode()).isEqualTo(400);
        // refresh during the outage is also a 503, not a 401 (so clients keep the session instead of dropping it)
        assertThat(redisDown.refresh("some-refresh-token").statusCode()).isEqualTo(503);
    }

    @Test
    @DisplayName("LO-API-15 a stale session cannot be resurrected by logout + login of the same user (new, distinct token)")
    void reLoginAfterLogoutIssuesFreshSession() {
        String email = uniqueEmail("lo15");
        api.register(email);
        String first = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        api.logout(first);
        String second = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        assertThat(second).isNotEqualTo(first);
        assertThat(api.refresh(first).statusCode()).isEqualTo(401);
        assertThat(api.refresh(second).statusCode()).isEqualTo(200);
    }
}
