package com.spenticals.auth.e2e;

import static org.junit.jupiter.api.Assumptions.assumeTrue;

import com.spenticals.SpenticalsApplication;
import com.spenticals.db.ScratchDb;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

/**
 * Shared plumbing for the login/logout API tests: boots the REAL application (real security chain, real JPA, real
 * password hashing) against a scratch Postgres created by {@link ScratchDb} (never the owner's DB) and talks to it over
 * HTTP. Tests skip without Postgres unless SPENTICALS_TEST_REQUIRE_PG=true.
 */
final class AuthApiHarness implements AutoCloseable {

    static final ObjectMapper JSON = new ObjectMapper();
    static final String PASSWORD = "Password123!";
    private static final int CLOSED_PORT = 6391;
    private static final HttpClient HTTP = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    final ScratchDb db;
    final ConfigurableApplicationContext ctx;
    private final boolean ownsDb;

    private AuthApiHarness(ScratchDb db, ConfigurableApplicationContext ctx, boolean ownsDb) {
        this.db = db;
        this.ctx = ctx;
        this.ownsDb = ownsDb;
    }

    /** Limits so high that suites which are not about throttling/cooldown never trip them (all calls come from one IP). */
    private static final String[] RELAXED = {
        "--spenticals.security.otp-resend-cooldown-seconds=0",
        "--spenticals.security.login-throttle.max-failures-per-identifier-ip=1000000",
        "--spenticals.security.login-throttle.max-failures-per-identifier=1000000",
        "--spenticals.security.login-throttle.max-failures-per-ip=1000000",
    };

    /**
     * Memory-store app (no Redis needed) on a fresh scratch DB with the lockout and the OTP resend cooldown relaxed
     * (suites for those features use {@link #memoryStrict}). Skips the calling test class without Postgres.
     */
    static AuthApiHarness memory(String... extra) throws SQLException {
        return memoryStrict(concatAll(RELAXED, extra));
    }

    /** Memory-store app with the PRODUCTION defaults for lockout and cooldown, plus whatever {@code extra} overrides. */
    static AuthApiHarness memoryStrict(String... extra) throws SQLException {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        ScratchDb db = ScratchDb.create();
        try {
            return new AuthApiHarness(db, boot(db, concat("--spenticals.stores.type=memory", extra)), true);
        } catch (RuntimeException startupFailed) {
            db.close(); // never leak the scratch DB when the app refuses to start (config validation tests)
            throw startupFailed;
        }
    }

    /**
     * App on the REAL Redis stores against the Redis in {@code SPENTICALS_TEST_REDIS_URL} (default redis://localhost:6379).
     * Skipped when unreachable; with {@code SPENTICALS_TEST_REQUIRE_REDIS=true} an unreachable Redis fails the build.
     * Never flushes: tests use unique identifiers, and callers keep the per-IP limit high (that counter outlives a run).
     */
    static AuthApiHarness redisReal(String... extra) throws SQLException {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        java.net.URI uri = java.net.URI.create(
                System.getenv().getOrDefault("SPENTICALS_TEST_REDIS_URL", "redis://localhost:6379"));
        int port = uri.getPort() < 0 ? 6379 : uri.getPort();
        String host = uri.getHost() == null ? "localhost" : uri.getHost();
        boolean reachable;
        try (java.net.Socket sock = new java.net.Socket()) {
            sock.connect(new java.net.InetSocketAddress(host, port), 1500);
            reachable = true;
        } catch (java.io.IOException e) {
            reachable = false;
        }
        if (!reachable && "true".equalsIgnoreCase(System.getenv().getOrDefault("SPENTICALS_TEST_REQUIRE_REDIS",
                System.getProperty("spenticals.test.requireRedis", "false")))) {
            throw new IllegalStateException("SPENTICALS_TEST_REQUIRE_REDIS=true but Redis is unreachable at " + uri);
        }
        assumeTrue(reachable, "No reachable Redis at " + uri + " - skipping");
        java.util.List<String> args = new java.util.ArrayList<>(java.util.List.of(
                "--spenticals.stores.type=redis", "--spring.data.redis.host=" + host,
                "--spring.data.redis.port=" + port, "--spring.data.redis.timeout=2000"));
        if (uri.getUserInfo() != null) {
            String ui = uri.getUserInfo();
            args.add("--spring.data.redis.password=" + (ui.contains(":") ? ui.substring(ui.indexOf(':') + 1) : ui));
        }
        ScratchDb db = ScratchDb.create();
        try {
            return new AuthApiHarness(db, boot(db, concatAll(args.toArray(new String[0]), extra)), true);
        } catch (RuntimeException startupFailed) {
            db.close();
            throw startupFailed;
        }
    }

    private static String[] concatAll(String[] a, String[] b) {
        String[] all = new String[a.length + b.length];
        System.arraycopy(a, 0, all, 0, a.length);
        System.arraycopy(b, 0, all, a.length, b.length);
        return all;
    }

    static String header(HttpResponse<String> r, String name) {
        return r.headers().firstValue(name).orElse(null);
    }

    /** Second app instance on the SAME database, with the Redis stores pointing at a closed port (= Redis outage). */
    AuthApiHarness redisDown() {
        return new AuthApiHarness(db, boot(db, "--spenticals.stores.type=redis"), false);
    }

    private static String[] concat(String first, String... rest) {
        String[] all = new String[rest.length + 1];
        all[0] = first;
        System.arraycopy(rest, 0, all, 1, rest.length);
        return all;
    }

    private static ConfigurableApplicationContext boot(ScratchDb db, String... extra) {
        String[] base = {
            "--spring.datasource.url=" + db.url(),
            "--spring.datasource.username=" + db.user(),
            "--spring.datasource.password=" + db.password(),
            "--server.port=0",
            "--spenticals.security.require-verified-email=false", // see ProfileModesE2ETest
            "--spenticals.security.rate-limiter.enabled=false", // suites that are not about rate limiting share one IP
            "--spring.main.banner-mode=off",
            "--spring.jpa.show-sql=false",
            "--logging.level.com.spenticals=WARN",
            "--spenticals.security.expose-dev-codes=true",
            "--spenticals.security.otp-phone-enabled=true", // phone OTP is off by default; the phone suites opt in
            "--spring.data.redis.port=" + CLOSED_PORT,
            "--spring.data.redis.host=127.0.0.1",
            "--spring.data.redis.timeout=500",
        };
        // Spring Boot joins repeated command-line properties into a comma list ("6391,6399"): later arguments must REPLACE
        java.util.Map<String, String> merged = new java.util.LinkedHashMap<>();
        for (String a : concatAll(base, extra)) {
            int eq = a.indexOf('=');
            merged.put(eq < 0 ? a : a.substring(0, eq), a);
        }
        String[] all = merged.values().toArray(new String[0]);
        return new SpringApplicationBuilder(SpenticalsApplication.class).web(WebApplicationType.SERVLET).run(all);
    }

    @Override
    public void close() throws SQLException {
        ctx.close();
        if (ownsDb) {
            db.close();
        }
    }

    // ---- HTTP -------------------------------------------------------------------------------------------------

    private String base() {
        return "http://localhost:" + ctx.getEnvironment().getProperty("local.server.port") + "/api/v1";
    }

    HttpResponse<String> post(String path, Map<String, ?> body) {
        try {
            return raw("POST", path, "application/json", JSON.writeValueAsString(body), null);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    HttpResponse<String> raw(String method, String path, String contentType, String body, String bearer) {
        try {
            var b = HttpRequest.newBuilder(URI.create(base() + path))
                    .timeout(Duration.ofSeconds(180))
                    .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                            : HttpRequest.BodyPublishers.ofString(body));
            if (contentType != null) {
                b.header("Content-Type", contentType);
            }
            if (bearer != null) {
                b.header("Authorization", "Bearer " + bearer);
            }
            return HTTP.send(b.build(), HttpResponse.BodyHandlers.ofString());
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    HttpResponse<String> me(String accessToken) {
        return raw("GET", "/users/me", null, null, accessToken);
    }

    static JsonNode json(HttpResponse<String> r) {
        try {
            return JSON.readTree(r.body());
        } catch (Exception e) {
            throw new IllegalStateException("not JSON: " + r.body(), e);
        }
    }

    static JsonNode data(HttpResponse<String> r) {
        return json(r).path("data");
    }

    // ---- fixtures ---------------------------------------------------------------------------------------------

    static String uniqueEmail(String tag) {
        return tag + "-" + UUID.randomUUID().toString().substring(0, 8) + "@example.com";
    }

    /** Registers a user through the API (201) and returns the register response's data node (tokens). */
    JsonNode register(String email, String phone, String password) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("email", email);
        body.put("password", password);
        body.put("fullName", "Auth Test");
        if (phone != null) {
            body.put("phone", phone);
        }
        var r = post("/auth/register", body);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("register failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    JsonNode register(String email) {
        return register(email, null, PASSWORD);
    }

    HttpResponse<String> login(String username, String password) {
        return post("/auth/login", Map.of("username", username, "password", password));
    }

    /** Successful login: returns the data node (accessToken, refreshToken, ...). */
    JsonNode loginOk(String username, String password) {
        var r = login(username, password);
        if (r.statusCode() != 200) {
            throw new IllegalStateException("login failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    HttpResponse<String> refresh(String refreshToken) {
        return post("/auth/refresh-token", Map.of("refreshToken", refreshToken));
    }

    HttpResponse<String> logout(String refreshToken) {
        return post("/auth/logout", Map.of("refreshToken", refreshToken));
    }

    void setStatus(String email, String status) throws SQLException {
        try (Connection c = db.connect();
                PreparedStatement ps = c.prepareStatement("update users set status=?::user_status where lower(email)=lower(?)")) {
            ps.setString(1, status);
            ps.setString(2, email);
            ps.executeUpdate();
        }
    }

    /** Dev OTP exposed by the API (expose-dev-codes=true). */
    String sendOtp(String destination) {
        var r = post("/auth/otp/send", Map.of("destination", destination));
        if (r.statusCode() != 200) {
            throw new IllegalStateException("otp send failed: " + r.statusCode() + " " + r.body());
        }
        return data(r).path("devOtp").asText();
    }

    String forgotToken(String destination) {
        return data(post("/auth/password/forgot", Map.of("destination", destination))).path("devResetToken").asText();
    }

    /** Never equal to {@code otp}. */
    static String wrongOtp(String otp) {
        return "000000".equals(otp) ? "111111" : "000000";
    }

    JsonNode accessClaims(String accessToken) {
        try {
            String payload = accessToken.split("\\.")[1];
            return JSON.readTree(java.util.Base64.getUrlDecoder().decode(payload));
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
