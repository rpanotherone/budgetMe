package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.allocs;
import static com.spenticals.plans.PlansApi.plans;
import static com.spenticals.plans.PlansApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.plans.PlansApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * Tenant isolation of plans, allocations and summaries. User B has no relation to user A's group: every endpoint under
 * A's group answers B with the SAME 404 as for a group that never existed and changes nothing. A plan id or category id
 * of group A used under B's own group is a 404 as well.
 */
class PlansCrossTenantE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final String TRANSPORT = systemId("expense.transport");

    private static PlansApi api;
    private static Person a;
    private static Person b;
    private static String gidA;
    private static String gidB;
    private static String planA;
    private static String planB;
    private static String customA;

    @BeforeAll
    static void start() throws SQLException {
        api = PlansApi.start();
        a = api.newPerson("plan-tenant-a");
        b = api.newPerson("plan-tenant-b");
        gidA = api.createGroup(a, "A family", "FAMILY").path("id").asText();
        gidB = api.createGroup(b, "B family", "FAMILY").path("id").asText();
        planA = api.createPlan(a, gidA, 2026, 11, 1000).path("id").asText();
        planB = api.createPlan(b, gidB, 2026, 11, 1000).path("id").asText();
        customA = api.createCategory(a, gidA, "A secret", "EXPENSE", null).path("id").asText();
        api.putAllocation(a, gidA, planA, GROCERIES, 100);
        api.putAllocation(a, gidA, planA, customA, 50);
    }

    @AfterAll
    static void stop() throws SQLException {
        if (api != null) {
            api.close();
        }
    }

    private static Map<String, Object> body(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put((String) kv[i], kv[i + 1]);
        }
        return m;
    }

    /** Every request B can send under group {@code g}, naming plan {@code p} and category {@code c}. */
    private static Map<String, Function<Person, HttpResponse<String>>> requests(String g, String p, String c) {
        Map<String, Function<Person, HttpResponse<String>>> m = new LinkedHashMap<>();
        m.put("list plans", x -> api.get(plans(g), x));
        m.put("list plans all flags", x -> api.get(plans(g) + "?includeArchived=true&month=2026-11", x));
        m.put("create plan", x -> api.post(plans(g), body("year", 2026, "month", 12, "totalAmount", 5), x));
        m.put("create plan copy", x -> api.post(plans(g), body("year", 2026, "month", 12, "copyFromPrevious", true), x));
        m.put("get plan", x -> api.get(plans(g) + "/" + p, x));
        m.put("patch plan", x -> api.patch(plans(g) + "/" + p, body("name", "Hacked", "totalAmount", 1), x));
        m.put("archive plan", x -> api.post(plans(g) + "/" + p + "/archive", null, x));
        m.put("restore plan", x -> api.post(plans(g) + "/" + p + "/restore", null, x));
        m.put("delete plan", x -> api.delete(plans(g) + "/" + p, x));
        m.put("summary", x -> api.get(plans(g) + "/" + p + "/summary", x));
        m.put("current", x -> api.get(plans(g) + "/current?month=2026-11", x));
        m.put("list allocations", x -> api.get(allocs(g, p), x));
        m.put("bulk replace", x -> api.put(allocs(g, p), body("allocations", List.of(body("categoryId", GROCERIES, "amount", 1))), x));
        m.put("put allocation", x -> api.put(allocs(g, p) + "/" + c, body("amount", 5), x));
        m.put("patch threshold", x -> api.patch(allocs(g, p) + "/" + c, body("alertThresholdPct", 90), x));
        m.put("delete allocation", x -> api.delete(allocs(g, p) + "/" + c, x));
        return m;
    }

    private static String snapshot() throws SQLException {
        return api.scalar("select count(*) from plans") + "/" + api.scalar("select count(*) from budget_allocations") + "/"
                + api.text("select string_agg(id::text || name || total_amount::text || coalesce(archived_at::text,''), ',' order by id) from plans")
                + "/" + api.text("select string_agg(id::text || allocated_amount::text || coalesce(alert_threshold_pct::text,''), ',' order by id) from budget_allocations");
    }

    @Test
    void outsiderGetsTheSame404AsForAGhostGroupOnEveryEndpointAndChangesNothing() throws SQLException {
        String before = snapshot();
        String ghost = UUID.randomUUID().toString();
        var real = requests(gidA, planA, GROCERIES);
        var fake = requests(ghost, planA, GROCERIES);
        for (String name : real.keySet()) {
            HttpResponse<String> r = real.get(name).apply(b);
            HttpResponse<String> g = fake.get(name).apply(b);
            assertThat(r.statusCode()).as(name + ": " + r.body()).isEqualTo(404);
            assertThat(g.statusCode()).as(name).isEqualTo(404);
            assertThat(r.body()).as(name + " body identical to a ghost group").isEqualTo(g.body());
            assertThat(PlansApi.json(r).path("message").asText()).isEqualTo("Group not found");
        }
        assertThat(snapshot()).isEqualTo(before);
    }

    @Test
    void aPlanIdOfAnotherGroupIs404UnderMyOwnGroupAndChangesNothing() throws SQLException {
        String before = snapshot();
        // B is a member of gidB but planA belongs to gidA
        var reqs = requests(gidB, planA, GROCERIES);
        for (String name : List.of("get plan", "patch plan", "archive plan", "restore plan", "delete plan", "summary",
                "list allocations", "bulk replace", "put allocation", "patch threshold", "delete allocation")) {
            HttpResponse<String> r = reqs.get(name).apply(b);
            assertThat(r.statusCode()).as(name + ": " + r.body()).isEqualTo(404);
            assertThat(PlansApi.json(r).path("message").asText()).as(name).isEqualTo("Plan not found");
        }
        assertThat(snapshot()).isEqualTo(before);
    }

    @Test
    void aCategoryOfAnotherGroupCannotBeBudgetedAndIsNeverRevealed() throws SQLException {
        String before = snapshot();
        var put = api.put(allocs(gidB, planB) + "/" + customA, body("amount", 5), b);
        assertThat(put.statusCode()).isEqualTo(404);
        assertThat(PlansApi.json(put).path("message").asText()).isEqualTo("Category not found");
        var bulk = api.put(allocs(gidB, planB), body("allocations", List.of(body("categoryId", customA, "amount", 5))), b);
        assertThat(bulk.statusCode()).isEqualTo(404);
        assertThat(PlansApi.json(bulk).path("message").asText()).isEqualTo("Category not found");
        assertThat(snapshot()).isEqualTo(before);
        // and B's own summary shows nothing of A
        JsonNode s = PlansApi.data(api.get(plans(gidB) + "/" + planB + "/summary", b));
        assertThat(s.path("categories")).isEmpty();
        assertThat(PlansApi.data(api.get(plans(gidB), b))).hasSize(1);
    }

    @Test
    void transactionsOfAnotherGroupsPlanNeverCountInMySummary() throws SQLException {
        api.insertTransaction(planA, GROCERIES, a.id(), "123", "EXPENSE", "2026-11-05");
        JsonNode sA = PlansApi.data(api.get(plans(gidA) + "/" + planA + "/summary", a));
        assertThat(sA.path("spentAmount").decimalValue()).isEqualByComparingTo("123");
        api.putAllocation(b, gidB, planB, GROCERIES, 100);
        JsonNode sB = PlansApi.data(api.get(plans(gidB) + "/" + planB + "/summary", b));
        assertThat(sB.path("spentAmount").decimalValue()).isEqualByComparingTo("0");
        assertThat(sB.path("categories").get(0).path("spentAmount").decimalValue()).isEqualByComparingTo("0");
    }

    @Test
    void anOutsiderCannotJoinTheirWayIntoPlansWithoutMembershipAndAViewerOfAnotherGroupIsStillAnOutsider() {
        // C is a VIEWER in group B only: still an outsider for group A
        Person c = api.newPerson("plan-tenant-c");
        JsonNode groupB = api.createGroup(b, "B2", "FAMILY");
        api.addMember(b, groupB, c, "VIEWER");
        var r = api.get(plans(gidA) + "/" + planA + "/summary", c);
        assertThat(r.statusCode()).isEqualTo(404);
        assertThat(PlansApi.json(r).path("message").asText()).isEqualTo("Group not found");
        // and a removed member loses access
        Person d = api.newPerson("plan-tenant-d");
        JsonNode g = api.createGroup(a, "A2", "FAMILY");
        api.addMember(a, g, d, "EDITOR");
        String gid = g.path("id").asText();
        assertThat(api.get(plans(gid), d).statusCode()).isEqualTo(200);
        assertThat(api.delete("/groups/" + gid + "/members/" + d.id(), a).statusCode()).isEqualTo(200);
        assertThat(api.get(plans(gid), d).statusCode()).isEqualTo(404);
        assertThat(api.post(plans(gid), body("year", 2026, "month", 1), d).statusCode()).isEqualTo(404);
    }
}
