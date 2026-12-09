package com.spenticals.groups;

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
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

/**
 * Boots the REAL application (security chain, JPA, Flyway V1-V3) on a throw-away Postgres created by
 * {@link ScratchDb} and talks to it over HTTP. Memory stores (no Redis needed). Skips without Postgres unless
 * SPENTICALS_TEST_REQUIRE_PG=true.
 */
final class GroupsApi implements AutoCloseable {

    static final ObjectMapper JSON = new ObjectMapper();
    static final String PASSWORD = "Password123!";
    private static final HttpClient HTTP = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    /** A registered user with a valid access token. */
    record Person(String email, UUID id, String token) {
    }

    final ScratchDb db;
    final ConfigurableApplicationContext ctx;

    private GroupsApi(ScratchDb db, ConfigurableApplicationContext ctx) {
        this.db = db;
        this.ctx = ctx;
    }

    static GroupsApi start(String... extra) throws SQLException {
        assumeTrue(ScratchDb.available(), "No reachable Postgres - skipping");
        ScratchDb db = ScratchDb.create();
        try {
            Map<String, String> args = new LinkedHashMap<>();
            for (String a : new String[] {
                "--spring.datasource.url=" + db.url(),
                "--spring.datasource.username=" + db.user(),
                "--spring.datasource.password=" + db.password(),
                "--server.port=0",
                "--spenticals.security.require-verified-email=false", // see ProfileModesE2ETest
                "--spenticals.security.rate-limiter.enabled=false", // suites that are not about rate limiting share one IP
                "--spring.main.banner-mode=off",
                "--spring.jpa.show-sql=false",
                "--logging.level.com.spenticals=WARN",
                "--logging.level.org.hibernate.engine.internal.StatisticalLoggingSessionEventListener=WARN",
                "--spenticals.stores.type=memory",
                "--spenticals.security.otp-resend-cooldown-seconds=0",
                "--spenticals.security.group-join-throttle.max-attempts-per-user=1000000",
                "--spenticals.security.group-join-throttle.max-attempts-per-ip=1000000",
                "--spring.jpa.properties.hibernate.generate_statistics=true",
            }) {
                args.put(a.substring(0, a.indexOf('=')), a);
            }
            for (String a : extra) { // later arguments replace earlier ones
                args.put(a.substring(0, a.indexOf('=')), a);
            }
            ConfigurableApplicationContext ctx = new SpringApplicationBuilder(SpenticalsApplication.class)
                    .web(WebApplicationType.SERVLET).run(args.values().toArray(new String[0]));
            return new GroupsApi(db, ctx);
        } catch (RuntimeException startupFailed) {
            db.close();
            throw startupFailed;
        }
    }

    @Override
    public void close() throws SQLException {
        ctx.close();
        db.close();
    }

    // ---- HTTP -------------------------------------------------------------------------------------------------

    String base() {
        return "http://localhost:" + ctx.getEnvironment().getProperty("local.server.port") + "/api/v1";
    }

    HttpResponse<String> call(String method, String path, Object body, String token) {
        try {
            String payload = body == null ? null : body instanceof String s ? s : JSON.writeValueAsString(body);
            var b = HttpRequest.newBuilder(URI.create(base() + path)).timeout(Duration.ofSeconds(60))
                    .method(method, payload == null ? HttpRequest.BodyPublishers.noBody()
                            : HttpRequest.BodyPublishers.ofString(payload));
            if (payload != null) {
                b.header("Content-Type", "application/json");
            }
            if (token != null) {
                b.header("Authorization", "Bearer " + token);
            }
            return HTTP.send(b.build(), HttpResponse.BodyHandlers.ofString());
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    HttpResponse<String> get(String path, Person p) {
        return call("GET", path, null, p.token());
    }

    HttpResponse<String> post(String path, Object body, Person p) {
        return call("POST", path, body, p.token());
    }

    HttpResponse<String> patch(String path, Object body, Person p) {
        return call("PATCH", path, body, p.token());
    }

    HttpResponse<String> delete(String path, Person p) {
        return call("DELETE", path, null, p.token());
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

    Person newPerson(String tag) {
        String email = tag + "-" + UUID.randomUUID().toString().substring(0, 8) + "@example.com";
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("email", email);
        body.put("password", PASSWORD);
        body.put("fullName", "Person " + tag);
        var r = call("POST", "/auth/register", body, null);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("register failed: " + r.statusCode() + " " + r.body());
        }
        String token = data(r).path("accessToken").asText();
        var me = call("GET", "/users/me", null, token);
        return new Person(email, UUID.fromString(data(me).path("id").asText()), token);
    }

    /** Creates a group through the API (expects 201) and returns its data node. */
    JsonNode createGroup(Person owner, String name, String type) {
        var r = post("/groups", Map.of("name", name, "type", type), owner);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("create group failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    /** {@code joiner} joins by code (VIEWER) and, when {@code role} is given, the owner sets that role. */
    void addMember(Person owner, JsonNode group, Person joiner, String role) {
        var j = post("/groups/join", Map.of("inviteCode", group.path("inviteCode").asText()), joiner);
        if (j.statusCode() != 201) {
            throw new IllegalStateException("join failed: " + j.statusCode() + " " + j.body());
        }
        if (role != null && !"VIEWER".equals(role)) {
            var c = patch("/groups/" + group.path("id").asText() + "/members/" + joiner.id(), Map.of("role", role), owner);
            if (c.statusCode() != 200) {
                throw new IllegalStateException("role change failed: " + c.statusCode() + " " + c.body());
            }
        }
    }

    // ---- direct database access (assertions and fixtures that bypass the API) -----------------------------------

    long scalar(String sql, Object... params) throws SQLException {
        try (Connection c = db.connect(); PreparedStatement ps = c.prepareStatement(sql)) {
            for (int i = 0; i < params.length; i++) {
                ps.setObject(i + 1, params[i]);
            }
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getLong(1);
            }
        }
    }

    String text(String sql, Object... params) throws SQLException {
        try (Connection c = db.connect(); PreparedStatement ps = c.prepareStatement(sql)) {
            for (int i = 0; i < params.length; i++) {
                ps.setObject(i + 1, params[i]);
            }
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? rs.getString(1) : null;
            }
        }
    }

    void exec(String sql, Object... params) throws SQLException {
        try (Connection c = db.connect(); PreparedStatement ps = c.prepareStatement(sql)) {
            for (int i = 0; i < params.length; i++) {
                ps.setObject(i + 1, params[i]);
            }
            ps.executeUpdate();
        }
    }

    long adminCount(String groupId) throws SQLException {
        return scalar("select count(*) from group_members where group_id = ?::uuid and role = 'ADMIN'", groupId);
    }

    long memberCount(String groupId) throws SQLException {
        return scalar("select count(*) from group_members where group_id = ?::uuid", groupId);
    }
}
