package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.HexFormat;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;

/**
 * The real application on the REAL Redis stores (SPENTICALS_TEST_REDIS_URL): the session lifecycle with the real Lua
 * scripts, and BE-024 end to end over HTTP (a corrupted per-user index key must give 503s, no stray token key, and the
 * reset token must survive). IDs RD-API-xx. Only keys of this test are touched; nothing is flushed.
 */
class AuthRealRedisE2ETest {

    private static AuthApiHarness api;
    private static StringRedisTemplate redis;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.redisReal("--spenticals.security.login-throttle.max-failures-per-ip=1000000",
                "--spenticals.security.otp-resend-cooldown-seconds=0");
        redis = api.ctx.getBean(StringRedisTemplate.class);
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static String indexKey(String userId) throws Exception {
        return "spenticals:refresh-user:" + HexFormat.of().formatHex(
                MessageDigest.getInstance("SHA-256").digest(userId.getBytes(StandardCharsets.UTF_8)));
    }

    private String userId(JsonNode tokens) {
        return api.accessClaims(tokens.path("accessToken").asText()).path("uid").asText();
    }

    private String passwordHash(String email) throws Exception {
        try (Connection c = api.db.connect();
                PreparedStatement ps = c.prepareStatement("select password_hash from users where lower(email)=lower(?)")) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getString(1);
            }
        }
    }

    private long refreshKeyCount() {
        return redis.keys("spenticals:refresh:*").size();
    }

    @Test
    @DisplayName("RD-API-01 real Redis: register, login, rotation (single use), logout, reset = all sessions revoked")
    void sessionLifecycleOnRealRedis() {
        String email = uniqueEmail("rd01");
        JsonNode reg = api.register(email);
        JsonNode s1 = api.loginOk(email, PASSWORD);
        JsonNode s2 = api.loginOk(email, PASSWORD);

        HttpResponse<String> rotated = api.refresh(s1.path("refreshToken").asText());
        assertThat(rotated.statusCode()).isEqualTo(200);
        assertThat(api.refresh(s1.path("refreshToken").asText()).statusCode()).as("rotated token replay").isEqualTo(401);

        assertThat(api.logout(s2.path("refreshToken").asText()).statusCode()).isEqualTo(200);
        assertThat(api.refresh(s2.path("refreshToken").asText()).statusCode()).isEqualTo(401);
        assertThat(api.logout(s2.path("refreshToken").asText()).statusCode()).as("double logout").isEqualTo(200);

        String newToken = data(rotated).path("refreshToken").asText();
        String reset = api.forgotToken(email);
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", reset, "newPassword", "ResetPass789!")).statusCode())
                .isEqualTo(200);
        assertThat(api.refresh(newToken).statusCode()).as("reset revokes every session").isEqualTo(401);
        assertThat(api.refresh(reg.path("refreshToken").asText()).statusCode()).isEqualTo(401);
        assertThat(api.login(email, "ResetPass789!").statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("RD-API-02 BE-024: corrupted per-user index key -> login/logout/reset are 503 (never 500), no stray token key, reset token restored")
    void corruptedIndexGives503NotFiveHundred() throws Exception {
        String email = uniqueEmail("rd02");
        JsonNode reg = api.register(email);
        String uid = userId(reg);
        String idx = indexKey(uid);
        String healthy = reg.path("refreshToken").asText();
        String resetToken = api.forgotToken(email);
        String hashBefore = passwordHash(email);

        try {
            redis.delete(idx);
            redis.opsForValue().set(idx, "x"); // a string where the script expects a set

            long before = refreshKeyCount();
            HttpResponse<String> login = api.login(email, PASSWORD);
            assertThat(login.statusCode()).as(login.body()).isEqualTo(503);
            assertThat(login.body()).doesNotContain("WRONGTYPE").doesNotContain("Exception").doesNotContain("accessToken");
            assertThat(refreshKeyCount()).as("no stray token key after the failed login").isEqualTo(before);

            HttpResponse<String> logout = api.logout(healthy);
            assertThat(logout.statusCode()).as(logout.body()).isEqualTo(503);
            assertThat(api.logout(healthy).statusCode()).as("retry is a harmless no-op").isEqualTo(200);

            HttpResponse<String> reset = api.post("/auth/password/reset",
                    Map.of("resetToken", resetToken, "newPassword", "ResetPass789!"));
            assertThat(reset.statusCode()).as(reset.body()).isEqualTo(503);
            assertThat(json(reset).path("message").asText())
                    .isEqualTo("Service temporarily unavailable. Please try again later.");
            assertThat(passwordHash(email)).as("failed reset must not change the password").isEqualTo(hashBefore);

            // repair the index: the SAME reset token works exactly once, the old password stops working
            redis.delete(idx);
            assertThat(api.post("/auth/password/reset", Map.of("resetToken", resetToken, "newPassword", "ResetPass789!"))
                    .statusCode()).as("restored token").isEqualTo(200);
            assertThat(api.post("/auth/password/reset", Map.of("resetToken", resetToken, "newPassword", "Another789Pass!"))
                    .statusCode()).as("single use").isEqualTo(400);
            assertThat(api.login(email, "ResetPass789!").statusCode()).isEqualTo(200);
            assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(401);
        } finally {
            redis.delete(idx);
        }
    }

    @Test
    @DisplayName("RD-API-03 real Redis: concurrent refresh of one token has exactly one winner (atomic GETDEL)")
    void concurrentRefreshOneWinner() throws Exception {
        String email = uniqueEmail("rd03");
        api.register(email);
        for (int round = 0; round < 5; round++) {
            String t = api.loginOk(email, PASSWORD).path("refreshToken").asText();
            var tasks = new java.util.ArrayList<java.util.concurrent.Callable<Integer>>();
            for (int i = 0; i < 8; i++) {
                tasks.add(() -> api.refresh(t).statusCode());
            }
            var codes = Race.run(tasks);
            assertThat(codes.stream().filter(c -> c == 200).count()).as(codes.toString()).isEqualTo(1);
        }
    }

    @Test
    @DisplayName("RD-API-04 real Redis: no raw e-mail, phone, OTP digits, password or token appear in Redis keys or values")
    void noPlaintextInRedis() {
        String email = uniqueEmail("rd04");
        JsonNode reg = api.register(email);
        String otp = api.sendOtp(email);
        api.forgotToken(email);
        String needle = email.substring(0, email.indexOf('@'));
        for (String key : redis.keys("*")) {
            String value = String.valueOf(redis.type(key).code().equals("string") ? redis.opsForValue().get(key) : "");
            assertThat(key).as("key").doesNotContain(needle).doesNotContain(reg.path("refreshToken").asText());
            assertThat(value).as("value of " + key).doesNotContain(needle).doesNotContain(PASSWORD)
                    .doesNotContain(reg.path("refreshToken").asText());
            if (key.contains(":otp:") || key.contains("otp")) {
                assertThat(value).as("OTP value of " + key).isNotEqualTo(otp);
            }
        }
    }
}
