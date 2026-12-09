package com.spenticals.auth;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.read.ListAppender;
import com.spenticals.SpenticalsApplication;
import com.spenticals.auth.service.InMemoryRefreshTokenStore;
import com.spenticals.auth.service.InMemoryVerificationCodeStore;
import com.spenticals.auth.service.RedisRefreshTokenStore;
import com.spenticals.auth.service.RedisVerificationCodeStore;
import com.spenticals.auth.service.RefreshTokenStore;
import com.spenticals.auth.service.VerificationCodeStore;
import com.spenticals.db.ScratchDb;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Map;
import java.util.stream.Collectors;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

/**
 * Boots the REAL application against a scratch Postgres (never the owner's DB: spring.datasource.url is always
 * passed explicitly) to verify store selection, fail-fast on bad config, the Redis-down 503 path and the
 * register/login/refresh/logout + OTP lockout flows in memory mode. No Redis is required or contacted
 * (the "down" tests point at a closed port).
 */
class StoresContextTest {

    private static final int CLOSED_PORT = 6391;
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final HttpClient HTTP = HttpClient.newHttpClient();
    private static ScratchDb db;

    @BeforeAll
    static void init() throws Exception {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        db = ScratchDb.create();
    }

    @AfterAll
    static void done() throws SQLException {
        if (db != null) {
            db.close();
        }
    }

    private static ConfigurableApplicationContext boot(String... extra) {
        String[] base = {
            "--spring.datasource.url=" + db.url(),
            "--spring.datasource.username=" + db.user(),
            "--spring.datasource.password=" + db.password(),
            "--server.port=0",
            "--spenticals.security.require-verified-email=false", // see ProfileModesE2ETest
            "--spring.main.banner-mode=off",
            "--spring.jpa.show-sql=false",
            "--spring.data.redis.port=" + CLOSED_PORT,
            "--spring.data.redis.host=127.0.0.1",
            "--spring.data.redis.timeout=500",
        };
        boolean cooldownGiven = java.util.Arrays.stream(extra)
                .anyMatch(a -> a.startsWith("--spenticals.security.otp-resend-cooldown-seconds="));
        java.util.List<String> args = new java.util.ArrayList<>(java.util.List.of(base));
        if (!cooldownGiven) {
            args.add("--spenticals.security.otp-resend-cooldown-seconds=0"); // most tests send repeatedly
        }
        args.addAll(java.util.List.of(extra));
        String[] all = args.toArray(new String[0]);
        return new SpringApplicationBuilder(SpenticalsApplication.class).web(WebApplicationType.SERVLET).run(all);
    }

    private static String port(ConfigurableApplicationContext ctx) {
        return ctx.getEnvironment().getProperty("local.server.port");
    }

    private static HttpResponse<String> post(ConfigurableApplicationContext ctx, String path, Map<String, Object> body)
            throws Exception {
        HttpRequest req = HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + "/api/v1" + path))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(JSON.writeValueAsString(body))).build();
        return HTTP.send(req, HttpResponse.BodyHandlers.ofString());
    }

    private static JsonNode data(HttpResponse<String> r) throws Exception {
        return JSON.readTree(r.body()).path("data");
    }

    private static long userCount(String email) throws SQLException {
        try (Connection c = db.connect();
                var ps = c.prepareStatement("select count(*) from users where lower(email)=lower(?)")) {
            ps.setString(1, email);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getLong(1);
            }
        }
    }

    // ---- store selection -------------------------------------------------------------------------------------

    @Test
    void memoryTypeUsesMemoryBeansOnly() {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            assertThat(ctx.getBeansOfType(VerificationCodeStore.class).values())
                    .singleElement().isInstanceOf(InMemoryVerificationCodeStore.class);
            assertThat(ctx.getBeansOfType(RefreshTokenStore.class).values())
                    .singleElement().isInstanceOf(InMemoryRefreshTokenStore.class);
            assertThat(ctx.getBeansOfType(RedisVerificationCodeStore.class)).isEmpty();
            assertThat(ctx.getBeansOfType(RedisRefreshTokenStore.class)).isEmpty();
        }
    }

    @Test
    void redisTypeUsesRedisBeansAndStartsWithoutRedis() {
        try (var ctx = boot("--spenticals.stores.type=redis")) {
            assertThat(ctx.getBean(VerificationCodeStore.class)).isInstanceOf(RedisVerificationCodeStore.class);
            assertThat(ctx.getBean(RefreshTokenStore.class)).isInstanceOf(RedisRefreshTokenStore.class);
            assertThat(ctx.getBeansOfType(InMemoryVerificationCodeStore.class)).isEmpty();
            assertThat(ctx.getBeansOfType(InMemoryRefreshTokenStore.class)).isEmpty();
        }
    }

    @Test
    void defaultWhenUnsetIsRedis() {
        // SPENTICALS_STORES_TYPE is not set in the test env; application.yml default must be redis.
        assumeTrue(System.getenv("SPENTICALS_STORES_TYPE") == null);
        try (var ctx = boot()) {
            assertThat(ctx.getBean(VerificationCodeStore.class)).isInstanceOf(RedisVerificationCodeStore.class);
        }
    }

    @Test
    void invalidTypeFailsFast() {
        for (String bad : new String[] {"banana", "redis ", "none", ""}) {
            Throwable t = org.junit.jupiter.api.Assertions.assertThrows(Throwable.class,
                    () -> boot("--spenticals.stores.type=" + bad).close(), "type='" + bad + "'");
            String msg = rootChain(t);
            System.out.println("[stores.type='" + bad + "'] -> " + msg);
        }
    }

    private static String rootChain(Throwable t) {
        StringBuilder sb = new StringBuilder();
        for (Throwable c = t; c != null; c = c.getCause()) {
            sb.append(c.getClass().getSimpleName()).append(": ").append(c.getMessage()).append(" <- ");
        }
        return sb.toString();
    }

    // ---- memory-mode flows -----------------------------------------------------------------------------------

    @Test
    void registerLoginRefreshRotationLogoutFlowInMemory() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "flow@example.com", "password", "Password123!",
                    "fullName", "Flow User"));
            assertThat(reg.statusCode()).isIn(200, 201);
            String r1 = data(reg).path("refreshToken").asText();
            assertThat(r1).isNotBlank();

            var login = post(ctx, "/auth/login", Map.of("username", "flow@example.com", "password", "Password123!"));
            assertThat(login.statusCode()).isEqualTo(200);
            String r2 = data(login).path("refreshToken").asText();
            assertThat(r2).isNotEqualTo(r1);

            var ref = post(ctx, "/auth/refresh-token", Map.of("refreshToken", r2));
            assertThat(ref.statusCode()).isEqualTo(200);
            String r3 = data(ref).path("refreshToken").asText();
            assertThat(r3).isNotBlank().isNotEqualTo(r2);

            assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken", r2)).statusCode())
                    .as("rotated token must be rejected").isEqualTo(401);

            assertThat(post(ctx, "/auth/logout", Map.of("refreshToken", r3)).statusCode()).isIn(200, 204);
            assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken", r3)).statusCode())
                    .as("revoked token must be rejected").isEqualTo(401);
            // the register-time token is still independent and valid
            assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken", r1)).statusCode()).isEqualTo(200);
        }
    }

    @Test
    void otpLockoutUsesAtomicCounterInMemory() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.expose-dev-codes=true",
                "--spenticals.security.otp-max-attempts=3")) {
            String dest = "lock@example.com";
            String otp = data(post(ctx, "/auth/otp/send", Map.of("destination", dest))).path("devOtp").asText();
            if (otp.isEmpty()) {
                // field name differs: find any 6-digit text value
                String body = post(ctx, "/auth/otp/send", Map.of("destination", dest)).body();
                var m = java.util.regex.Pattern.compile("\"(\\d{6})\"").matcher(body);
                assertThat(m.find()).as("dev otp in response: " + body).isTrue();
                otp = m.group(1);
            }
            String wrong = otp.equals("000000") ? "111111" : "000000";
            for (int i = 0; i < 3; i++) {
                assertThat(post(ctx, "/auth/otp/verify", Map.of("destination", dest, "otp", wrong)).statusCode())
                        .isEqualTo(400);
            }
            // locked out: even the right code is now rejected
            assertThat(post(ctx, "/auth/otp/verify", Map.of("destination", dest, "otp", otp)).statusCode())
                    .isEqualTo(400);
        }
    }

    @Test
    void otpSuccessAndNoOtpInLogsInMemory() throws Exception {
        ListAppender<ILoggingEvent> logs = new ListAppender<>();
        Logger root = (Logger) LoggerFactory.getLogger(org.slf4j.Logger.ROOT_LOGGER_NAME);
        logs.start();
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.expose-dev-codes=true")) {
            root.addAppender(logs);
            String body = post(ctx, "/auth/otp/send", Map.of("destination", "log@example.com")).body();
            var m = java.util.regex.Pattern.compile("\"(\\d{6})\"").matcher(body);
            assertThat(m.find()).isTrue();
            String otp = m.group(1);
            var v = post(ctx, "/auth/otp/verify", Map.of("destination", "log@example.com", "otp", otp));
            assertThat(v.statusCode()).isEqualTo(200);
            String all = logs.list.stream().map(ILoggingEvent::getFormattedMessage).collect(Collectors.joining("\n"));
            assertThat(all).doesNotContain("\"" + otp + "\"").doesNotContain("otp=" + otp).doesNotContain(otp + ",");
        } finally {
            root.detachAppender(logs);
        }
    }

    // ---- Redis down (closed port) -----------------------------------------------------------------------------

    @Test
    void redisDownGives503GenericNoLeaks() throws Exception {
        ListAppender<ILoggingEvent> logs = new ListAppender<>();
        Logger root = (Logger) LoggerFactory.getLogger(org.slf4j.Logger.ROOT_LOGGER_NAME);
        logs.start();
        // existing user created while in memory mode, so login/forgot have a real account to hit
        try (var mem = boot("--spenticals.stores.type=memory")) {
            assertThat(post(mem, "/auth/register", Map.of("email", "exists@example.com", "password", "Password123!",
                    "fullName", "Exists")).statusCode()).isIn(200, 201);
        }
        String dest = "secret-dest@example.com";
        try (var ctx = boot("--spenticals.stores.type=redis")) {
            root.addAppender(logs);
            record Call(String path, Map<String, Object> body, int expected) {
            }
            var calls = new Call[] {
                new Call("/auth/otp/send", Map.of("destination", dest), 503),
                new Call("/auth/otp/verify", Map.of("destination", dest, "otp", "123456"), 503),
                new Call("/auth/login", Map.of("username", "exists@example.com", "password", "Password123!"), 503),
                new Call("/auth/refresh-token", Map.of("refreshToken", "sometoken"), 503),
                new Call("/auth/logout", Map.of("refreshToken", "sometoken"), 503),
                new Call("/auth/password/reset", Map.of("resetToken", "tok", "newPassword", "Password123!"), 503),
                new Call("/auth/password/forgot", Map.of("destination", "exists@example.com"), 200),
            };
            for (Call c : calls) {
                var r = post(ctx, c.path(), c.body());
                assertThat(r.statusCode()).as(c.path() + " -> " + r.body()).isEqualTo(c.expected());
                if (c.expected() == 503) {
                    assertGeneric(r.body());
                } else {
                    // forgot-password is best effort: identical generic 200 as for unknown accounts, no token
                    assertThat(r.body()).doesNotContain("resetToken\":\"");
                }
            }
            // Register: must roll back (user NOT left behind) because the token is issued inside the transaction.
            var reg = post(ctx, "/auth/register", Map.of("email", "orphan@example.com", "password", "Password123!",
                    "fullName", "Orphan"));
            System.out.println("[redis down] register -> " + reg.statusCode() + " " + reg.body());
            assertGeneric(reg.body());
            System.out.println("[redis down] users row for orphan@example.com = " + userCount("orphan@example.com"));
            assertThat(reg.statusCode()).isEqualTo(503);
            assertThat(userCount("orphan@example.com")).as("register must roll back when token issuance fails")
                    .isZero();
            // Unknown account: same 200 as the existing one (and the same store round-trip, see timing test)
            var unknown = post(ctx, "/auth/password/forgot", Map.of("destination", "nobody@example.com"));
            System.out.println("[redis down] forgot(unknown) -> " + unknown.statusCode());
            assertThat(unknown.statusCode()).isEqualTo(200);
        } finally {
            root.detachAppender(logs);
        }
        String all = logs.list.stream().map(e -> e.getFormattedMessage() + (e.getThrowableProxy() == null ? ""
                : " THROWABLE:" + e.getThrowableProxy().getClassName())).collect(Collectors.joining("\n"));
        assertThat(all).doesNotContain(dest).doesNotContain("123456");
        assertThat(all).contains("Session store unavailable");
        System.out.println("[redis down] log lines mentioning store: "
                + logs.list.stream().filter(e -> e.getFormattedMessage().contains("Session store")).count());
    }

    private static void assertGeneric(String body) throws Exception {
        JsonNode n = JSON.readTree(body);
        assertThat(n.path("message").asText()).isEqualTo("Service temporarily unavailable. Please try again later.");
        assertThat(body).doesNotContain("127.0.0.1").doesNotContain("localhost").doesNotContain(String.valueOf(CLOSED_PORT))
                .doesNotContain("Exception").doesNotContain("at com.").doesNotContain("lettuce")
                .doesNotContain("redis").doesNotContain("Redis").doesNotContain("Connection refused");
    }

    @Test
    void forgotPasswordTimingDoesNotRevealAccountDuringRedisOutage() throws Exception {
        try (var mem = boot("--spenticals.stores.type=memory")) {
            assertThat(post(mem, "/auth/register", Map.of("email", "timing@example.com", "password", "Password123!",
                    "fullName", "Timing")).statusCode()).isIn(200, 201);
        }
        try (var ctx = boot("--spenticals.stores.type=redis")) {
            long existing = 0;
            long unknown = 0;
            String bodyExisting = null;
            String bodyUnknown = null;
            post(ctx, "/auth/password/forgot", Map.of("destination", "warmup@example.com")); // JIT / pool warm-up
            for (int i = 0; i < 3; i++) {
                long t0 = System.nanoTime();
                var a = post(ctx, "/auth/password/forgot", Map.of("destination", "timing@example.com"));
                existing += System.nanoTime() - t0;
                t0 = System.nanoTime();
                var b = post(ctx, "/auth/password/forgot", Map.of("destination", "nobody" + i + "@example.com"));
                unknown += System.nanoTime() - t0;
                assertThat(a.statusCode()).isEqualTo(200);
                assertThat(b.statusCode()).isEqualTo(200);
                bodyExisting = a.body();
                bodyUnknown = b.body();
            }
            long diffMs = Math.abs(existing - unknown) / 3 / 1_000_000;
            System.out.println("[redis down] forgot avg existing=" + existing / 3_000_000 + "ms unknown="
                    + unknown / 3_000_000 + "ms");
            assertThat(diffMs).as("average timing difference between existing and unknown account (ms)")
                    .isLessThan(400);
            assertThat(JSON.readTree(bodyExisting).path("data")).isEqualTo(JSON.readTree(bodyUnknown).path("data"));
        }
    }

    // ---- actuator health probes -------------------------------------------------------------------------------

    private static HttpResponse<String> get(ConfigurableApplicationContext ctx, String path) throws Exception {
        HttpRequest req = HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + path)).GET().build();
        return HTTP.send(req, HttpResponse.BodyHandlers.ofString());
    }

    @Test
    void healthProbesArePublicOtherActuatorAndApiStayProtected() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            for (String p : new String[] {"/actuator/health/liveness", "/actuator/health/readiness"}) {
                var r = get(ctx, p);
                assertThat(r.statusCode()).as(p + " -> " + r.body()).isEqualTo(200);
                assertThat(JSON.readTree(r.body()).path("status").asText()).isEqualTo("UP");
                assertThat(r.body()).doesNotContain("components").doesNotContain("details");
            }
            assertThat(get(ctx, "/actuator/info").statusCode()).isEqualTo(200);
            for (String p : new String[] {"/actuator/env", "/actuator/beans", "/actuator/metrics", "/api/v1/users/me"}) {
                assertThat(get(ctx, p).statusCode()).as(p).isIn(401, 403);
            }
        }
    }

    // ---- security-layer errors: 401 JSON for missing/invalid/expired tokens (clients refresh on 401) ------------------

    private static HttpResponse<String> getWith(ConfigurableApplicationContext ctx, String path, String... headers)
            throws Exception {
        var b = HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + path)).GET();
        for (int i = 0; i < headers.length; i += 2) {
            b.header(headers[i], headers[i + 1]);
        }
        return HTTP.send(b.build(), HttpResponse.BodyHandlers.ofString());
    }

    private static void assertUnauthorizedJson(HttpResponse<String> r) throws Exception {
        assertThat(r.statusCode()).isEqualTo(401);
        assertThat(r.headers().firstValue("Content-Type").orElse("")).startsWith("application/json");
        var n = JSON.readTree(r.body());
        assertThat(n.path("success").asBoolean(true)).isFalse();
        assertThat(n.path("message").asText()).isEqualTo("Authentication required");
        assertThat(n.path("data").isNull()).isTrue();
        // no token details / stack traces
        assertThat(r.body()).doesNotContain("expired").doesNotContain("signature").doesNotContain("Exception")
                .doesNotContain("at com.");
    }

    @Test
    void missingGarbageAndExpiredTokensGet401JsonValidTokenGets200() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "tok@example.com", "password", "Password123!",
                    "fullName", "Tok"));
            assertThat(reg.statusCode()).isIn(200, 201);
            String access = data(reg).path("accessToken").asText();
            String me = "/api/v1/users/me";

            assertThat(getWith(ctx, me, "Authorization", "Bearer " + access).statusCode()).isEqualTo(200);
            assertUnauthorizedJson(getWith(ctx, me));
            assertUnauthorizedJson(getWith(ctx, me, "Authorization", "Bearer garbage"));
            assertUnauthorizedJson(getWith(ctx, me, "Authorization", "Bearer " + access + "x"));

            // expired token signed with the real secret
            var props = ctx.getBean(com.spenticals.config.properties.SpenticalsProperties.class);
            var om = ctx.getBean(ObjectMapper.class);
            var user = new com.spenticals.users.entity.User();
            user.setId(java.util.UUID.randomUUID());
            user.setEmail("tok@example.com");
            var expiredIssuer = new com.spenticals.auth.security.JwtService(props, om) {
                @Override
                public java.time.Instant accessTokenExpiresAt() {
                    return java.time.Instant.now().minusSeconds(60);
                }
            };
            var expired = getWith(ctx, me, "Authorization", "Bearer " + expiredIssuer.createAccessToken(user));
            assertUnauthorizedJson(expired);
        }
    }

    @Test
    void publicEndpointsIgnoreStaleBearerAndHealthStaysPublic() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var r = HTTP.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx)
                            + "/api/v1/auth/otp/send"))
                    .header("Content-Type", "application/json").header("Authorization", "Bearer stale.garbage.token")
                    .POST(HttpRequest.BodyPublishers.ofString("{\"destination\":\"pub@example.com\"}")).build(),
                    HttpResponse.BodyHandlers.ofString());
            assertThat(r.statusCode()).isEqualTo(200);
            assertThat(getWith(ctx, "/actuator/health/liveness", "Authorization", "Bearer garbage").statusCode())
                    .isEqualTo(200);
        }
    }

    @Test
    void unauthorizedResponsesStillCarryCorsHeadersForAllowedOrigins() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var r = getWith(ctx, "/api/v1/users/me", "Origin", "http://localhost:5555");
            assertThat(r.statusCode()).isEqualTo(401);
            assertThat(r.headers().firstValue("Access-Control-Allow-Origin")).contains("http://localhost:5555");
            var denied = getWith(ctx, "/api/v1/users/me", "Origin", "http://evil.example.com");
            assertThat(denied.headers().firstValue("Access-Control-Allow-Origin")).isEmpty();
            // preflight still works
            var pre = HTTP.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + "/api/v1/users/me"))
                    .header("Origin", "http://localhost:5555").header("Access-Control-Request-Method", "GET")
                    .header("Access-Control-Request-Headers", "authorization")
                    .method("OPTIONS", HttpRequest.BodyPublishers.noBody()).build(),
                    HttpResponse.BodyHandlers.ofString());
            assertThat(pre.statusCode()).isEqualTo(200);
        }
    }

    // ---- error responses of the whole chain keep their real status (no blanket 401) -----------------------------

    private static HttpResponse<String> send(ConfigurableApplicationContext ctx, String method, String path,
            String contentType, String body, String token) throws Exception {
        var b = HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + path))
                .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                        : HttpRequest.BodyPublishers.ofString(body));
        if (contentType != null) {
            b.header("Content-Type", contentType);
        }
        if (token != null) {
            b.header("Authorization", "Bearer " + token);
        }
        return HTTP.send(b.build(), HttpResponse.BodyHandlers.ofString());
    }

    private static void assertJsonError(HttpResponse<String> r, int status) throws Exception {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(status);
        var n = JSON.readTree(r.body());
        assertThat(n.path("success").asBoolean(true)).isFalse();
        assertThat(n.path("message").asText()).isNotBlank();
        assertThat(r.body()).doesNotContain("Exception").doesNotContain("at com.").doesNotContain("kaboom");
    }

    @Test
    void realStatusesAreKeptForNonSecurityErrors() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.test.routes=true")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "err@example.com", "password", "Password123!",
                    "fullName", "Err"));
            String token = data(reg).path("accessToken").asText();
            String json = "application/json";

            assertJsonError(send(ctx, "GET", "/api/v1/nope", null, null, token), 404);
            assertJsonError(send(ctx, "PUT", "/api/v1/auth/login", json, "{}", token), 405);
            assertJsonError(send(ctx, "POST", "/api/v1/auth/login", json, "{bad", token), 400);
            assertJsonError(send(ctx, "POST", "/api/v1/auth/login", "text/plain", "x", token), 415);
            // same without a token on a public route (no blanket 401 either)
            assertJsonError(send(ctx, "POST", "/api/v1/auth/login", json, "{bad", null), 400);
            assertJsonError(send(ctx, "POST", "/api/v1/auth/login", "text/plain", "x", null), 415);
            // unhandled exception -> generic 500, no details
            assertJsonError(send(ctx, "GET", "/api/v1/test-only/boom", null, null, token), 500);
            // authenticated but forbidden -> AccessDeniedHandler 403 JSON
            var forbidden = send(ctx, "GET", "/api/v1/test-only/forbidden", null, null, token);
            assertJsonError(forbidden, 403);
            assertThat(JSON.readTree(forbidden.body()).path("message").asText()).isEqualTo("Access denied");
            // unauthenticated on a protected route is still 401, with CORS headers
            assertUnauthorizedJson(getWith(ctx, "/api/v1/nope"));
            var cors = getWith(ctx, "/api/v1/users/me", "Origin", "http://localhost:5555");
            assertThat(cors.statusCode()).isEqualTo(401);
            assertThat(cors.headers().firstValue("Access-Control-Allow-Origin")).contains("http://localhost:5555");
            // an unauthenticated request for the forbidden route is a 401, not a 403
            assertUnauthorizedJson(getWith(ctx, "/api/v1/test-only/forbidden"));
        }
    }

    @Test
    void refreshForDeletedUserIs401AndPasswordResetRevokesSessions() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.expose-dev-codes=true")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "reset@example.com", "password", "Password123!",
                    "fullName", "Reset"));
            String oldRefresh = data(reg).path("refreshToken").asText();
            var forgot = post(ctx, "/auth/password/forgot", Map.of("destination", "reset@example.com"));
            String resetToken = data(forgot).path("devResetToken").asText();
            assertThat(post(ctx, "/auth/password/reset", Map.of("resetToken", resetToken,
                    "newPassword", "NewPassword456!")).statusCode()).isEqualTo(200);

            var stale = post(ctx, "/auth/refresh-token", Map.of("refreshToken", oldRefresh));
            assertThat(stale.statusCode()).isEqualTo(401);
            var login = post(ctx, "/auth/login", Map.of("username", "reset@example.com",
                    "password", "NewPassword456!"));
            assertThat(login.statusCode()).isEqualTo(200);
            assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken",
                    data(login).path("refreshToken").asText())).statusCode()).isEqualTo(200);

            // deleted user: the session is simply invalid (401), not 404
            var reg2 = post(ctx, "/auth/register", Map.of("email", "gone@example.com", "password", "Password123!",
                    "fullName", "Gone"));
            String goneRefresh = data(reg2).path("refreshToken").asText();
            // the user owns a PERSONAL group since registration: remove it (and its membership) first, in one transaction
            try (Connection c = db.connect(); var st = c.createStatement()) {
                c.setAutoCommit(false);
                st.executeUpdate("delete from group_members where user_id=(select id from users where email='gone@example.com')");
                st.executeUpdate("delete from groups where owner_id=(select id from users where email='gone@example.com')");
                st.executeUpdate("delete from users where email='gone@example.com'");
                c.commit();
            }
            assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken", goneRefresh)).statusCode())
                    .isEqualTo(401);
        }
    }

    // ---- Redis health indicator follows the store type ------------------------------------------------------------

    @Test
    void healthIgnoresRedisInMemoryModeButGoesDownWithRedisStoresWhenRedisIsDown() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            assertThat(get(ctx, "/actuator/health").statusCode()).isEqualTo(200);
        }
        try (var ctx = boot("--spenticals.stores.type=redis")) {
            assertThat(get(ctx, "/actuator/health").statusCode()).isEqualTo(503);
            // probes stay UP: liveness/readiness do not depend on Redis
            assertThat(get(ctx, "/actuator/health/liveness").statusCode()).isEqualTo(200);
            assertThat(get(ctx, "/actuator/health/readiness").statusCode()).isEqualTo(200);
        }
    }

    // ---- /error in ApiResponse shape; error dispatch for unauthenticated container-level errors -----------------------

    private static String raw(ConfigurableApplicationContext ctx, String request) throws Exception {
        try (var s = new java.net.Socket("localhost", Integer.parseInt(port(ctx)))) {
            s.setSoTimeout(5000);
            s.getOutputStream().write(request.getBytes(java.nio.charset.StandardCharsets.US_ASCII));
            s.getOutputStream().flush();
            return new String(s.getInputStream().readAllBytes(), java.nio.charset.StandardCharsets.UTF_8);
        }
    }
    @Test
    void errorEndpointAndContainerErrorsUseTheApiResponseShape() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.test.routes=true")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "errep@example.com", "password", "Password123!",
                    "fullName", "Errep"));
            String token = data(reg).path("accessToken").asText();

            // direct GET /error (no error attributes): ApiResponse 404, not Boot's {"status":999,"error":"None"}
            var direct = send(ctx, "GET", "/error", null, null, token);
            assertJsonError(direct, 404);
            assertThat(direct.body()).doesNotContain("\"status\"").doesNotContain("timestamp");

            // Unauthenticated request whose handler calls response.sendError(409): the container forwards to /error
            // as an ERROR dispatch. That dispatch must be permitted, otherwise the real status is rewritten to 401.
            var sent = send(ctx, "POST", "/api/v1/auth/test-send-error", "application/json", "{}", null);
            assertJsonError(sent, 409);
            assertThat(JSON.readTree(sent.body()).path("message").asText()).isEqualTo("Conflict");
        }
    }

    @Test
    void unauthenticatedRequestsToProtectedOrUnknownRoutesAre401ByDesign() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.test.routes=true")) {
            // "authenticated by default": the security layer answers before routing, so unknown routes, wrong
            // methods and handler errors all look like 401 to an unauthenticated caller (pinned on purpose).
            assertUnauthorizedJson(send(ctx, "GET", "/api/v1/nope", null, null, null));
            assertUnauthorizedJson(send(ctx, "PUT", "/api/v1/auth/login", "application/json", "{}", null));
            assertUnauthorizedJson(send(ctx, "GET", "/api/v1/test-only/boom", null, null, null));
            assertUnauthorizedJson(send(ctx, "GET", "/error", null, null, null));
        }
    }

    @Test
    void knownLimitationInvalidPercentEncodingIsRejectedByTomcatBeforeSpringSeesIt() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            String res = raw(ctx, "GET /api/v1/%zz HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n");
            assertThat(res).startsWith("HTTP/1.1 400"); // Tomcat's own (HTML) page, documented in LOCAL_SETUP.md
        }
    }

    // ---- V-1: fullName must not be blank on update ----------------------------------------------------------------

    @Test
    void profileUpdateRejectsBlankFullNameAndKeepsNullAsUnchanged() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var reg = post(ctx, "/auth/register", Map.of("email", "vname@example.com", "password", "Password123!",
                    "fullName", "Vera Name"));
            String token = data(reg).path("accessToken").asText();
            String json = "application/json";
            for (String blank : new String[] {"", "   ", "\u2003", "\u00A0", "\u200B", "\uFEFF", " \u200B\u2003 "}) {
                var r = send(ctx, "PUT", "/api/v1/users/me", json, "{\"fullName\":\"" + blank + "\"}", token);
                assertJsonError(r, 400);
                assertThat(JSON.readTree(r.body()).path("message").asText()).isEqualTo("fullName must not be blank");
            }
            // null / absent = unchanged; other fields still update
            var ok = send(ctx, "PUT", "/api/v1/users/me", json, "{\"locale\":\"en-GB\"}", token);
            assertThat(ok.statusCode()).isEqualTo(200);
            assertThat(JSON.readTree(ok.body()).path("data").path("fullName").asText()).isEqualTo("Vera Name");
            // a real name is accepted and trimmed
            var renamed = send(ctx, "PUT", "/api/v1/users/me", json, "{\"fullName\":\"  Vera N  \"}", token);
            assertThat(JSON.readTree(renamed.body()).path("data").path("fullName").asText()).isEqualTo("Vera N");
            // a name with Unicode whitespace around real text is trimmed (Unicode-aware)
            var uni = send(ctx, "PUT", "/api/v1/users/me", json, "{\"fullName\":\"\u2003Vera Z\u00A0\u200B\"}", token);
            assertThat(JSON.readTree(uni.body()).path("data").path("fullName").asText()).isEqualTo("Vera Z");
            // register has the same rule
            var badReg = post(ctx, "/auth/register", Map.of("email", "blank@example.com", "password", "Password123!",
                    "fullName", "   "));
            assertThat(badReg.statusCode()).isEqualTo(400);
            var badReg2 = post(ctx, "/auth/register", Map.of("email", "blank2@example.com", "password", "Password123!",
                    "fullName", " ​ "));
            assertThat(badReg2.statusCode()).isEqualTo(400);
        }
    }

    // ---- BE-029: OTP resend cooldown over HTTP ---------------------------------------------------------------------

    @Test
    void otpResendCooldownGives429WithRetryAfterAndApiResponseBody() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.otp-resend-cooldown-seconds=30")) {
            Map<String, Object> body = Map.of("destination", "cool@example.com");
            assertThat(post(ctx, "/auth/otp/send", body).statusCode()).isEqualTo(200);
            var blocked = post(ctx, "/auth/otp/send", body);
            assertThat(blocked.statusCode()).isEqualTo(429);
            long retryAfter = Long.parseLong(blocked.headers().firstValue("Retry-After").orElseThrow());
            assertThat(retryAfter).isBetween(1L, 30L);
            var n = JSON.readTree(blocked.body());
            assertThat(n.path("success").asBoolean(true)).isFalse();
            assertThat(n.path("message").asText()).isEqualTo("Please wait " + retryAfter
                    + " seconds before requesting another code");
            assertThat(n.path("data").isNull()).isTrue();
            // another destination and forgot-password (excluded) are not affected
            assertThat(post(ctx, "/auth/otp/send", Map.of("destination", "other@example.com")).statusCode())
                    .isEqualTo(200);
            for (int i = 0; i < 3; i++) {
                assertThat(post(ctx, "/auth/password/forgot", Map.of("destination", "cool@example.com")).statusCode())
                        .isEqualTo(200);
            }
        }
    }

    @Test
    void invalidCooldownConfigurationFailsStartupNamingTheProperty() {
        for (String bad : new String[] {"-1", "601", "abc"}) {
            assertThatThrownBy(() -> boot("--spenticals.stores.type=memory",
                    "--spenticals.security.otp-resend-cooldown-seconds=" + bad))
                    .hasStackTraceContaining("spenticals.security.otp-resend-cooldown-seconds");
        }
    }

    // ---- BE-040/041/043/044/045 ---------------------------------------------------------------------------------

    private static void setStatus(String email, String status) throws SQLException {
        try (Connection c = db.connect(); var ps = c.prepareStatement("update users set status=?::user_status where email=?")) {
            ps.setString(1, status);
            ps.setString(2, email);
            assertThat(ps.executeUpdate()).isEqualTo(1);
        }
    }

    @Test
    void inactiveOrBannedAccountsGetNoTokensFromRefreshOrOtpVerifyAndMeIsRefused() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.expose-dev-codes=true")) {
            for (String status : new String[] {"BANNED", "INACTIVE"}) {
                String email = status.toLowerCase() + "@example.com";
                var reg = post(ctx, "/auth/register", Map.of("email", email, "password", "Password123!",
                        "fullName", "Status User"));
                String access = data(reg).path("accessToken").asText();
                String refresh1 = data(reg).path("refreshToken").asText();
                String refresh2 = data(post(ctx, "/auth/login", Map.of("username", email,
                        "password", "Password123!"))).path("refreshToken").asText();
                assertThat(getWith(ctx, "/api/v1/users/me", "Authorization", "Bearer " + access).statusCode())
                        .isEqualTo(200);

                setStatus(email, status);

                // BE-040: refresh refuses with the generic 401 and ends the user's other sessions too
                var r1 = post(ctx, "/auth/refresh-token", Map.of("refreshToken", refresh1));
                assertThat(r1.statusCode()).isEqualTo(401);
                assertThat(JSON.readTree(r1.body()).path("message").asText())
                        .isEqualTo("Refresh token is invalid or expired");
                assertThat(post(ctx, "/auth/refresh-token", Map.of("refreshToken", refresh2)).statusCode())
                        .isEqualTo(401);
                // BE-041: OTP verify gives no tokens, same shape as for an unknown account
                String otp = JSON.readTree(post(ctx, "/auth/otp/send", Map.of("destination", email)).body())
                        .path("data").path("devOtp").asText();
                var v = post(ctx, "/auth/otp/verify", Map.of("destination", email, "otp", otp));
                assertThat(v.statusCode()).isEqualTo(200);
                assertThat(data(v).path("verified").asBoolean()).isTrue();
                assertThat(data(v).path("tokens").isNull()).isTrue();
                // BE-045 (1): the profile endpoint loads the row and refuses a non-active account
                assertUnauthorizedJson(getWith(ctx, "/api/v1/users/me", "Authorization", "Bearer " + access));
            }
        }
    }

    @Test
    void passwordLongerThan72BytesIs400WithAClearMessageEverywhere() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory", "--spenticals.security.expose-dev-codes=true")) {
            for (String pw : new String[] {"a".repeat(73), "a".repeat(100), "é".repeat(40)}) { // 80 bytes
                var r = post(ctx, "/auth/register", Map.of("email", "long@example.com", "password", pw,
                        "fullName", "Long Pw"));
                assertThat(r.statusCode()).as(pw.length() + " chars").isEqualTo(400);
                assertThat(JSON.readTree(r.body()).path("message").asText())
                        .startsWith("password must be at most 72 bytes");
            }
            assertThat(post(ctx, "/auth/register", Map.of("email", "ok72@example.com", "password", "a".repeat(72),
                    "fullName", "Ok Pw")).statusCode()).isEqualTo(201);
            assertThat(post(ctx, "/auth/register", Map.of("email", "short@example.com", "password", "short",
                    "fullName", "Short")).statusCode()).isEqualTo(400);
            String reset = JSON.readTree(post(ctx, "/auth/password/forgot", Map.of("destination", "ok72@example.com"))
                    .body()).path("data").path("devResetToken").asText();
            var tooLong = post(ctx, "/auth/password/reset", Map.of("resetToken", reset, "newPassword", "b".repeat(80)));
            assertThat(tooLong.statusCode()).isEqualTo(400);
            assertThat(JSON.readTree(tooLong.body()).path("message").asText())
                    .startsWith("newPassword must be at most 72 bytes");
            // the rejected request did not consume the token
            assertThat(post(ctx, "/auth/password/reset", Map.of("resetToken", reset, "newPassword", "b".repeat(72)))
                    .statusCode()).isEqualTo(200);
            // login with a > 72 byte password is a generic 401, never a 500
            assertThat(post(ctx, "/auth/login", Map.of("username", "ok72@example.com", "password", "c".repeat(100)))
                    .statusCode()).isEqualTo(401);
        }
    }

    @Test
    void controlCharactersAreRejectedAtTheBoundaryNever500() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var login = post(ctx, "/auth/login", Map.of("username", "a\u0000b@example.com", "password", "Password123!"));
            assertThat(login.statusCode()).isEqualTo(401);
            assertThat(JSON.readTree(login.body()).path("message").asText()).isEqualTo("Invalid username or password");
            var unknown = post(ctx, "/auth/login", Map.of("username", "nobody@example.com", "password", "Password123!"));
            assertThat(JSON.readTree(unknown.body())).isEqualTo(JSON.readTree(login.body()));

            record Case(String path, Map<String, Object> body) {
            }
            for (Case c : java.util.List.of(
                    new Case("/auth/otp/send", Map.of("destination", "a\u0000b")),
                    new Case("/auth/otp/verify", Map.of("destination", "a\u0000b", "otp", "123456")),
                    new Case("/auth/password/forgot", Map.of("destination", "a\u0000b")),
                    new Case("/auth/register", Map.of("email", "a\u0000b@example.com", "password", "Password123!",
                            "fullName", "Name")),
                    new Case("/auth/register", Map.of("email", "nul-name@example.com", "password", "Password123!",
                            "fullName", "Na\u0000me")),
                    new Case("/auth/register", Map.of("email", "nul-phone@example.com", "password", "Password123!",
                            "fullName", "Name", "phone", "+91\u0000123")))) {
                var r = post(ctx, c.path(), c.body());
                assertThat(r.statusCode()).as(c.path() + " " + c.body()).isEqualTo(400);
            }
            var reg = post(ctx, "/auth/register", Map.of("email", "ctl@example.com", "password", "Password123!",
                    "fullName", "Ctl"));
            String token = data(reg).path("accessToken").asText();
            for (String body : new String[] {"{\"phone\":\"1\\u00002\"}", "{\"fullName\":\"A\\u0000B\"}",
                    "{\"locale\":\"e\\u0000n\"}", "{\"avatarUrl\":\"x\\u0000\"}"}) {
                var r = send(ctx, "PUT", "/api/v1/users/me", "application/json", body, token);
                assertThat(r.statusCode()).as(body).isEqualTo(400);
            }
        }
    }

    // ---- BE-042 over HTTP -------------------------------------------------------------------------------------------

    @Test
    void loginLockoutGives429WithRetryAfterAndInvalidConfigFailsStartup() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory",
                "--spenticals.security.login-throttle.max-failures-per-identifier-ip=3")) {
            post(ctx, "/auth/register", Map.of("email", "lock@example.com", "password", "Password123!",
                    "fullName", "Lock User"));
            for (int i = 0; i < 3; i++) {
                assertThat(post(ctx, "/auth/login", Map.of("username", "lock@example.com", "password", "wrong-pw1"))
                        .statusCode()).isEqualTo(401);
            }
            // even the correct password is refused while locked
            var locked = post(ctx, "/auth/login", Map.of("username", "lock@example.com", "password", "Password123!"));
            assertThat(locked.statusCode()).isEqualTo(429);
            assertThat(Long.parseLong(locked.headers().firstValue("Retry-After").orElseThrow())).isBetween(1L, 900L);
            var n = JSON.readTree(locked.body());
            assertThat(n.path("success").asBoolean(true)).isFalse();
            assertThat(n.path("message").asText()).startsWith("Too many failed login attempts. Try again in ");
            // unknown user: same status and shape after the same number of failures
            for (int i = 0; i < 3; i++) {
                post(ctx, "/auth/login", Map.of("username", "ghost@example.com", "password", "wrong-pw1"));
            }
            var ghost = post(ctx, "/auth/login", Map.of("username", "ghost@example.com", "password", "wrong-pw1"));
            assertThat(ghost.statusCode()).isEqualTo(429);
            assertThat(ghost.body()).isEqualTo(locked.body());
        }
        for (String bad : new String[] {"0", "-5", "x"}) {
            assertThatThrownBy(() -> boot("--spenticals.stores.type=memory",
                    "--spenticals.security.login-throttle.max-failures-per-ip=" + bad))
                    .hasStackTraceContaining("login-throttle.max-failures-per-ip");
        }
    }

    // ---- INT-011: duplicate phone numbers are 409, never 500 --------------------------------------------------------

    @Test
    void duplicatePhoneIs409OnRegisterAndProfileUpdateAndConcurrentRegistersYieldOneCreated() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var first = post(ctx, "/auth/register", Map.of("email", "p1@example.com", "password", "Password123!",
                    "fullName", "Phone One", "phone", "+911111111111"));
            assertThat(first.statusCode()).isEqualTo(201);
            var dup = post(ctx, "/auth/register", Map.of("email", "p2@example.com", "password", "Password123!",
                    "fullName", "Phone Two", "phone", "+911111111111"));
            assertThat(dup.statusCode()).isEqualTo(409);
            assertThat(JSON.readTree(dup.body()).path("message").asText())
                    .isEqualTo("A user with this phone number already exists");
            assertThat(JSON.readTree(dup.body()).path("success").asBoolean(true)).isFalse();
            // the failed registration did not leave a user behind
            assertThat(userCount("p2@example.com")).isZero();

            // profile update to a number that belongs to someone else
            var second = post(ctx, "/auth/register", Map.of("email", "p3@example.com", "password", "Password123!",
                    "fullName", "Phone Three", "phone", "+912222222222"));
            String token = data(second).path("accessToken").asText();
            var upd = send(ctx, "PUT", "/api/v1/users/me", "application/json", "{\"phone\":\"+911111111111\"}", token);
            assertThat(upd.statusCode()).isEqualTo(409);
            assertThat(JSON.readTree(upd.body()).path("message").asText())
                    .isEqualTo("A user with this phone number already exists");
            // own number unchanged is fine
            assertThat(send(ctx, "PUT", "/api/v1/users/me", "application/json", "{\"phone\":\"+912222222222\"}",
                    token).statusCode()).isEqualTo(200);

            // concurrent duplicate registers: exactly one 201, the rest 409 (check-then-insert race caught)
            int n = 8;
            var pool = java.util.concurrent.Executors.newFixedThreadPool(n);
            var go = new java.util.concurrent.CountDownLatch(1);
            java.util.List<java.util.concurrent.Future<Integer>> fs = new java.util.ArrayList<>();
            for (int i = 0; i < n; i++) {
                final int idx = i;
                fs.add(pool.submit(() -> {
                    go.await();
                    return post(ctx, "/auth/register", Map.of("email", "race" + idx + "@example.com",
                            "password", "Password123!", "fullName", "Racer", "phone", "+913333333333")).statusCode();
                }));
            }
            go.countDown();
            int created = 0;
            int conflict = 0;
            for (var f : fs) {
                int code = f.get(60, java.util.concurrent.TimeUnit.SECONDS);
                created += code == 201 ? 1 : 0;
                conflict += code == 409 ? 1 : 0;
            }
            pool.shutdownNow();
            assertThat(created).isEqualTo(1);
            assertThat(conflict).isEqualTo(n - 1);
        }
    }

    // ---- INT-010: one phone rule for register, profile update and login-by-phone ------------------------------------

    private static HttpResponse<String> register(ConfigurableApplicationContext ctx, String email, String phone)
            throws Exception {
        var m = new java.util.HashMap<String, Object>();
        m.put("email", email);
        m.put("phone", phone);
        m.put("password", "Password123!");
        m.put("fullName", "Phone Rule");
        return post(ctx, "/auth/register", m);
    }

    @Test
    void phoneRuleAppliesToRegisterProfileLoginAndDuplicatesAreDetectedAfterNormalisation() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var ok = register(ctx, "ph1@example.com", "98765 43210"); // 10-digit shorthand -> +91
            assertThat(ok.statusCode()).isEqualTo(201);
            String token = data(ok).path("accessToken").asText();
            var me = getWith(ctx, "/api/v1/users/me", "Authorization", "Bearer " + token);
            assertThat(JSON.readTree(me.body()).path("data").path("phone").asText()).isEqualTo("+919876543210");

            // another spelling of the same number is a duplicate (409); invalid numbers are 400
            assertThat(register(ctx, "ph2@example.com", "+91 (98765) 43210").statusCode()).isEqualTo(409);
            for (String bad : new String[] {"12345", "abc", "+1234567", "+1234567890123456", "5876543210",
                    "+٩١٩٨٧٦٥٤٣٢١٠"}) {
                var r = register(ctx, "bad@example.com", bad);
                assertThat(r.statusCode()).as(bad).isEqualTo(400);
                assertThat(JSON.readTree(r.body()).path("message").asText()).contains("international format");
            }

            // login by phone with any spelling
            for (String spelling : new String[] {"+919876543210", "98765-43210", "+91 98765 43210"}) {
                assertThat(post(ctx, "/auth/login", Map.of("username", spelling, "password", "Password123!"))
                        .statusCode()).as(spelling).isEqualTo(200);
            }

            // profile update: normalised; duplicates after normalisation are 409; blank clears
            var second = register(ctx, "ph3@example.com", "+14155550123");
            String token2 = data(second).path("accessToken").asText();
            String json = "application/json";
            assertThat(send(ctx, "PUT", "/api/v1/users/me", json, "{\"phone\":\"9876543210\"}", token2).statusCode())
                    .isEqualTo(409);
            var upd2 = send(ctx, "PUT", "/api/v1/users/me", json, "{\"phone\":\"+1 (415) 555-0124\"}", token2);
            assertThat(JSON.readTree(upd2.body()).path("data").path("phone").asText()).isEqualTo("+14155550124");
            assertThat(send(ctx, "PUT", "/api/v1/users/me", json, "{\"phone\":\"nope\"}", token2).statusCode())
                    .isEqualTo(400);
            var cleared = send(ctx, "PUT", "/api/v1/users/me", json, "{\"phone\":\"  \"}", token2);
            assertThat(cleared.statusCode()).isEqualTo(200);
            assertThat(JSON.readTree(cleared.body()).path("data").path("phone").isNull()).isTrue();

            // a phone stored before the rule existed (only spaces removed) still logs in by its exact string
            try (Connection c = db.connect(); var ps = c.prepareStatement("update users set phone=? where email=?")) {
                ps.setString(1, "555-0100-legacy");
                ps.setString(2, "ph3@example.com");
                ps.executeUpdate();
            }
            assertThat(post(ctx, "/auth/login", Map.of("username", "555-0100-legacy", "password", "Password123!"))
                    .statusCode()).isEqualTo(200);
        }
    }

    // ---- BE-046: phone length is checked after normalisation (raw cap 64) -------------------------------------------

    @Test
    void phoneWithManySeparatorsIsValidatedAfterNormalisation() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory")) {
            var ok = register(ctx, "sep1@example.com", "  +91 (853) 997-5240 ");
            assertThat(ok.statusCode()).isEqualTo(201);
            assertThat(register(ctx, "sep2@example.com", "+91 - (853) - 997 - 5240").statusCode()).isEqualTo(409);
            String token = data(ok).path("accessToken").asText();
            assertThat(send(ctx, "PUT", "/api/v1/users/me", "application/json",
                    "{\"phone\":\"+1 (415) - 555 - 0155\"}", token).statusCode()).isEqualTo(200);
            // raw-input cap: 64 characters pass the size check (then normalisation decides), 65 do not
            String sixtyFour = "+91 85399 75241" + " ".repeat(64 - "+91 85399 75241".length());
            assertThat(sixtyFour).hasSize(64);
            assertThat(register(ctx, "sep3@example.com", sixtyFour).statusCode()).isEqualTo(201);
            var sixtyFive = register(ctx, "sep4@example.com", sixtyFour + " ");
            assertThat(sixtyFive.statusCode()).isEqualTo(400);
            assertThat(JSON.readTree(sixtyFive.body()).path("message").asText())
                    .isEqualTo("phone size must be between 0 and 64");
            // a long valid-looking number is still rejected by the E.164 rule after normalisation
            assertThat(register(ctx, "sep5@example.com", "+" + "1".repeat(20)).statusCode()).isEqualTo(400);
        }
    }

    // ---- CORS: Retry-After must be readable by the web app on 429 -------------------------------------------------------

    private static HttpResponse<String> crossOriginPost(ConfigurableApplicationContext ctx, String path, String json)
            throws Exception {
        return HTTP.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + "/api/v1" + path))
                .header("Content-Type", "application/json").header("Origin", "http://localhost:5555")
                .POST(HttpRequest.BodyPublishers.ofString(json)).build(), HttpResponse.BodyHandlers.ofString());
    }

    @Test
    void retryAfterIsExposedToCrossOriginClientsOnLoginLockoutAndOtpCooldown429() throws Exception {
        try (var ctx = boot("--spenticals.stores.type=memory",
                "--spenticals.security.login-throttle.max-failures-per-identifier-ip=2",
                "--spenticals.security.otp-resend-cooldown-seconds=30")) {
            // login lockout
            for (int i = 0; i < 2; i++) {
                crossOriginPost(ctx, "/auth/login", "{\"username\":\"cors@example.com\",\"password\":\"wrong-pw1\"}");
            }
            var locked = crossOriginPost(ctx, "/auth/login", "{\"username\":\"cors@example.com\",\"password\":\"wrong-pw1\"}");
            assertThat(locked.statusCode()).isEqualTo(429);
            assertThat(locked.headers().firstValue("Retry-After")).isPresent();
            assertThat(locked.headers().firstValue("Access-Control-Allow-Origin")).contains("http://localhost:5555");
            assertThat(locked.headers().firstValue("Access-Control-Expose-Headers").orElse("")).contains("Retry-After");

            // OTP resend cooldown
            assertThat(crossOriginPost(ctx, "/auth/otp/send", "{\"destination\":\"cors-otp@example.com\"}")
                    .statusCode()).isEqualTo(200);
            var blocked = crossOriginPost(ctx, "/auth/otp/send", "{\"destination\":\"cors-otp@example.com\"}");
            assertThat(blocked.statusCode()).isEqualTo(429);
            assertThat(blocked.headers().firstValue("Access-Control-Expose-Headers").orElse("")).contains("Retry-After");

            // Authorization is still exposed; preflight sanity check
            assertThat(blocked.headers().firstValue("Access-Control-Expose-Headers").orElse("")).contains("Authorization");
            var pre = HTTP.send(HttpRequest.newBuilder(URI.create("http://localhost:" + port(ctx) + "/api/v1/auth/login"))
                    .header("Origin", "http://localhost:5555").header("Access-Control-Request-Method", "POST")
                    .header("Access-Control-Request-Headers", "content-type")
                    .method("OPTIONS", HttpRequest.BodyPublishers.noBody()).build(), HttpResponse.BodyHandlers.ofString());
            assertThat(pre.statusCode()).isEqualTo(200);
            assertThat(pre.headers().firstValue("Access-Control-Allow-Origin")).contains("http://localhost:5555");
        }
    }
}
