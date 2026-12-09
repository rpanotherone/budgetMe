package com.spenticals.transactions;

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
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.UUID;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.context.ConfigurableApplicationContext;

/**
 * Boots the REAL application (security chain, JPA, Flyway V1-V4) on a throw-away Postgres created by
 * {@link ScratchDb} and talks to it over HTTP. Memory stores (no Redis needed). Skips without Postgres unless
 * SPENTICALS_TEST_REQUIRE_PG=true.
 */
final class TransactionsApi implements AutoCloseable {

    static final ObjectMapper JSON = new ObjectMapper();
    static final String PASSWORD = "Password123!";
    private static final HttpClient HTTP = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();

    /** A registered user with a valid access token. */
    record Person(String email, UUID id, String token) {
    }

    final ScratchDb db;
    final ConfigurableApplicationContext ctx;

    private TransactionsApi(ScratchDb db, ConfigurableApplicationContext ctx) {
        this.db = db;
        this.ctx = ctx;
    }

    static TransactionsApi start(String... extra) throws SQLException {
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
            return new TransactionsApi(db, ctx);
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

    // ---- categories helpers ---------------------------------------------------------------------------------------------

    /** Id of a seeded system category from its stable key (migration V4: md5 of the key), e.g. expense.groceries. */
    static String systemId(String key) {
        try {
            byte[] d = MessageDigest.getInstance("MD5").digest(("budgetme.category." + key).getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder();
            for (byte b : d) {
                hex.append(String.format("%02x", b));
            }
            String h = hex.toString();
            return h.substring(0, 8) + "-" + h.substring(8, 12) + "-" + h.substring(12, 16) + "-" + h.substring(16, 20) + "-" + h.substring(20);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    static String cats(String groupId) {
        return "/groups/" + groupId + "/categories";
    }

    /** Creates a category through the API (expects 201) and returns its data node. */
    JsonNode createCategory(Person p, String groupId, String name, String type, String parentId) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", name);
        body.put("type", type);
        if (parentId != null) {
            body.put("parentId", parentId);
        }
        var r = post(cats(groupId), body, p);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("create category failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    /** The group of the personal group id of a person. */
    String personalGroupId(Person p) {
        for (JsonNode g : data(get("/groups", p))) {
            if ("PERSONAL".equals(g.path("type").asText())) {
                return g.path("id").asText();
            }
        }
        throw new IllegalStateException("no personal group");
    }

    /** First node (depth first) with this effective name, or null. */
    static JsonNode find(JsonNode categories, String name) {
        for (JsonNode c : categories) {
            if (name.equals(c.path("name").asText())) {
                return c;
            }
            JsonNode inChild = find(c.path("children"), name);
            if (inChild != null) {
                return inChild;
            }
        }
        return null;
    }

    // ---- plans / budgets helpers --------------------------------------------------------------------------------------

    static String plans(String groupId) {
        return "/groups/" + groupId + "/plans";
    }

    static String allocs(String groupId, String planId) {
        return plans(groupId) + "/" + planId + "/allocations";
    }

    /** Creates a plan through the API (expects 201) and returns its data node. */
    JsonNode createPlan(Person p, String groupId, int year, int month, Object total) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("year", year);
        body.put("month", month);
        if (total != null) {
            body.put("totalAmount", total);
        }
        var r = post(plans(groupId), body, p);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("create plan failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    /** PUT one allocation through the API (expects 200 or 201). */
    JsonNode putAllocation(Person p, String groupId, String planId, String categoryId, Object amount) {
        var r = call("PUT", allocs(groupId, planId) + "/" + categoryId, Map.of("amount", amount), p.token());
        if (r.statusCode() != 200 && r.statusCode() != 201) {
            throw new IllegalStateException("put allocation failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    HttpResponse<String> put(String path, Object body, Person p) {
        return call("PUT", path, body, p.token());
    }

    /** A transaction row inserted straight into the table (fixture); the group is the plan's group. */
    void insertTransaction(String planId, String categoryId, UUID userId, String amount, String type, String date)
            throws SQLException {
        exec("insert into transactions(group_id, plan_id, category_id, user_id, amount, type, txn_date) "
                + "select p.group_id, p.id, ?::uuid, ?::uuid, ?::numeric, ?::txn_type, ?::date from plans p where p.id = ?::uuid",
                categoryId, userId, amount, type, date, planId);
    }

    // ---- transactions helpers -----------------------------------------------------------------------------------------

    static String txns(String groupId) {
        return "/groups/" + groupId + "/transactions";
    }

    /** The JSON body of a create request. */
    static Map<String, Object> txnBody(String type, Object amount, String categoryId, String date, String description) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("type", type);
        m.put("amount", amount);
        m.put("categoryId", categoryId);
        m.put("txnDate", date);
        if (description != null) {
            m.put("description", description);
        }
        return m;
    }

    /** POST a transaction (no status check). */
    java.net.http.HttpResponse<String> addTxn(Person p, String groupId, String type, Object amount, String categoryId,
            String date, String description) {
        return post(txns(groupId), txnBody(type, amount, categoryId, date, description), p);
    }

    /** Creates a transaction through the API (expects 201) and returns its data node. */
    JsonNode createTxn(Person p, String groupId, String type, Object amount, String categoryId, String date,
            String description) {
        var r = addTxn(p, groupId, type, amount, categoryId, date, description);
        if (r.statusCode() != 201) {
            throw new IllegalStateException("create transaction failed: " + r.statusCode() + " " + r.body());
        }
        return data(r);
    }

    JsonNode expense(Person p, String groupId, Object amount, String categoryId, String date, String description) {
        return createTxn(p, groupId, "EXPENSE", amount, categoryId, date, description);
    }

    JsonNode income(Person p, String groupId, Object amount, String categoryId, String date, String description) {
        return createTxn(p, groupId, "INCOME", amount, categoryId, date, description);
    }
}
