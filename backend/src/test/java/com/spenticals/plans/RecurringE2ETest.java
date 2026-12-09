package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Recurring entries on the server: catch-up, no duplicates, roles, and what happens to an unusable category. */
class RecurringE2ETest {

    private static PlansApi api;

    @BeforeAll
    static void start() throws Exception {
        api = PlansApi.start("--spenticals.recurring.job-enabled=false");
    }

    @AfterAll
    static void stop() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static final String GROCERIES = PlansApi.systemId("expense.groceries");

    private static Map<String, Object> rule(String type, String category, String frequency, LocalDate start,
            LocalDate end) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("type", type);
        body.put("amount", "250.00");
        body.put("categoryId", category);
        body.put("description", "Milk");
        body.put("frequency", frequency);
        body.put("startDate", start.toString());
        if (end != null) {
            body.put("endDate", end.toString());
        }
        return body;
    }

    private static HttpResponse<String> create(PlansApi.Person p, String groupId, Map<String, Object> body) {
        return api.post("/groups/" + groupId + "/recurring", body, p);
    }

    private static long entries(String ruleId) throws Exception {
        return api.scalar("select count(*) from transactions where recurring_rule_id = ?::uuid", ruleId);
    }

    @Test
    void catchesUpEveryMissedDayOnceAndNeverRepeats() throws Exception {
        var p = api.newPerson("rec-a");
        String gid = api.personalGroupId(p);
        var r = create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", LocalDate.now().minusDays(3), null));
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        String id = data(r).path("id").asText();
        assertThat(entries(id)).isZero();

        var run = api.post("/groups/" + gid + "/recurring/process", Map.of(), p);
        assertThat(data(run).path("created").asInt()).isEqualTo(4);
        assertThat(entries(id)).isEqualTo(4);

        var again = api.post("/groups/" + gid + "/recurring/process", Map.of(), p);
        assertThat(data(again).path("created").asInt()).isZero();
        assertThat(entries(id)).isEqualTo(4);
        assertThat(api.get("/groups/" + gid + "/recurring", p).body()).contains("\"lastCreated\":\""
                + LocalDate.now() + "\"");
    }

    @Test
    void twoRunsAtTheSameTimeAddEachDayOnce() throws Exception {
        var p = api.newPerson("rec-b");
        String gid = api.personalGroupId(p);
        String id = data(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", LocalDate.now().minusDays(9), null)))
                .path("id").asText();

        List<CompletableFuture<HttpResponse<String>>> runs = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            runs.add(CompletableFuture.supplyAsync(() -> api.post("/groups/" + gid + "/recurring/process", Map.of(), p)));
        }
        for (var f : runs) {
            assertThat(f.get().statusCode()).isEqualTo(200);
        }
        assertThat(entries(id)).isEqualTo(10);
    }

    @Test
    void entriesCountAgainstTheMonthsBudgetPlan() throws Exception {
        var p = api.newPerson("rec-c");
        String gid = api.personalGroupId(p);
        LocalDate today = LocalDate.now();
        JsonNode plan = api.createPlan(p, gid, today.getYear(), today.getMonthValue(), "5000.00");
        String id = data(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", today, null))).path("id").asText();
        api.post("/groups/" + gid + "/recurring/process", Map.of(), p);
        assertThat(api.scalar("select count(*) from transactions where recurring_rule_id = ?::uuid "
                + "and plan_id = ?::uuid", id, plan.path("id").asText())).isEqualTo(1);
    }

    @Test
    void anEndedRuleStopsAndAFutureRuleWaits() throws Exception {
        var p = api.newPerson("rec-d");
        String gid = api.personalGroupId(p);
        LocalDate today = LocalDate.now();
        String ended = data(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", today.minusDays(5), today.minusDays(3))))
                .path("id").asText();
        String future = data(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", today.plusDays(5), null)))
                .path("id").asText();
        api.post("/groups/" + gid + "/recurring/process", Map.of(), p);
        assertThat(entries(ended)).isEqualTo(3);
        assertThat(entries(future)).isZero();
    }

    @Test
    void invalidRulesAreRefused() {
        var p = api.newPerson("rec-e");
        String gid = api.personalGroupId(p);
        LocalDate today = LocalDate.now();
        assertThat(create(p, gid, rule("INCOME", GROCERIES, "DAILY", today, null)).statusCode()).isEqualTo(400);
        assertThat(create(p, gid, rule("EXPENSE", GROCERIES, "HOURLY", today, null)).statusCode()).isEqualTo(400);
        assertThat(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", today, today.minusDays(1))).statusCode())
                .isEqualTo(400);
        var zero = rule("EXPENSE", GROCERIES, "DAILY", today, null);
        zero.put("amount", "0");
        assertThat(create(p, gid, zero).statusCode()).isEqualTo(400);
        assertThat(create(p, gid, rule("EXPENSE", java.util.UUID.randomUUID().toString(), "DAILY", today, null))
                .statusCode()).isEqualTo(404);
    }

    @Test
    void anArchivedCategorySkipsTheRuleAndKeepsItsDays() throws Exception {
        var p = api.newPerson("rec-f");
        String gid = api.personalGroupId(p);
        String cat = api.createCategory(p, gid, "Temp", "EXPENSE", null).path("id").asText();
        String id = data(create(p, gid, rule("EXPENSE", cat, "DAILY", LocalDate.now().minusDays(1), null)))
                .path("id").asText();
        api.exec("update categories set archived_at = now() where id = ?::uuid", cat);

        var run = api.post("/groups/" + gid + "/recurring/process", Map.of(), p);
        assertThat(data(run).path("skipped").asInt()).isEqualTo(1);
        assertThat(entries(id)).isZero();

        api.exec("update categories set archived_at = null where id = ?::uuid", cat);
        assertThat(data(api.post("/groups/" + gid + "/recurring/process", Map.of(), p)).path("created").asInt())
                .isEqualTo(2);
    }

    @Test
    void rolesAndTenancy() {
        var owner = api.newPerson("rec-g");
        var viewer = api.newPerson("rec-h");
        var stranger = api.newPerson("rec-i");
        JsonNode group = api.createGroup(owner, "Flat", "FAMILY");
        String gid = group.path("id").asText();
        api.addMember(owner, group, viewer, "VIEWER");
        LocalDate today = LocalDate.now();

        assertThat(create(viewer, gid, rule("EXPENSE", GROCERIES, "DAILY", today, null)).statusCode()).isEqualTo(403);
        assertThat(create(stranger, gid, rule("EXPENSE", GROCERIES, "DAILY", today, null)).statusCode()).isEqualTo(404);
        String id = data(create(owner, gid, rule("EXPENSE", GROCERIES, "DAILY", today, null))).path("id").asText();

        assertThat(api.get("/groups/" + gid + "/recurring", viewer).statusCode()).isEqualTo(200);
        assertThat(api.get("/groups/" + gid + "/recurring", stranger).statusCode()).isEqualTo(404);
        assertThat(api.delete("/groups/" + gid + "/recurring/" + id, viewer).statusCode()).isEqualTo(403);
        assertThat(api.delete("/groups/" + gid + "/recurring/" + id, owner).statusCode()).isEqualTo(200);
        assertThat(api.delete("/groups/" + gid + "/recurring/" + id, owner).statusCode()).isEqualTo(404);
        assertThat(api.get("/groups/" + gid + "/recurring", owner).body()).doesNotContain(id);
    }

    @Test
    void theDailyJobProcessesEveryGroup() throws Exception {
        var p = api.newPerson("rec-j");
        String gid = api.personalGroupId(p);
        String id = data(create(p, gid, rule("EXPENSE", GROCERIES, "DAILY", LocalDate.now().minusDays(1), null)))
                .path("id").asText();
        var service = api.ctx.getBean(com.spenticals.recurring.service.RecurringService.class);
        service.processAll();
        service.processAll();
        assertThat(entries(id)).isEqualTo(2);
    }
}
