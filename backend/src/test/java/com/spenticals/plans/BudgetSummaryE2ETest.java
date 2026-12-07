package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.allocs;
import static com.spenticals.plans.PlansApi.plans;
import static com.spenticals.plans.PlansApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.plans.PlansApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import jakarta.persistence.EntityManagerFactory;
import java.sql.SQLException;
import java.time.YearMonth;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** The summary and "current plan" endpoints with real transaction rows (inserted through JDBC). */
class BudgetSummaryE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final String MILK = systemId("expense.groceries.milk_dairy");
    private static final String TRANSPORT = systemId("expense.transport");
    private static final String FUEL = systemId("expense.transport.fuel");
    private static final String DINING = systemId("expense.dining");
    private static final String ENTERTAINMENT = systemId("expense.entertainment");
    private static final String HEALTH = systemId("expense.health");
    private static final String EDUCATION = systemId("expense.education");

    private static PlansApi api;

    @BeforeAll
    static void start() throws SQLException {
        api = PlansApi.start();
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

    private static JsonNode summary(Person p, String gid, String plan) {
        var r = api.get(plans(gid) + "/" + plan + "/summary", p);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        return PlansApi.data(r);
    }

    private static JsonNode row(JsonNode summary, String categoryId) {
        for (JsonNode c : summary.path("categories")) {
            if (categoryId.equals(c.path("categoryId").asText())) {
                return c;
            }
        }
        throw new AssertionError("no row for " + categoryId + " in " + summary);
    }

    private static void alloc(Person p, String gid, String plan, String category, Object amount, int pct) {
        var r = api.call("PUT", allocs(gid, plan) + "/" + category, body("amount", amount, "alertThresholdPct", pct), p.token());
        assertThat(r.statusCode()).as(r.body()).isIn(200, 201);
    }

    private static void spend(String plan, String category, Person who, String amount, String date) throws SQLException {
        api.insertTransaction(plan, category, who.id(), amount, "EXPENSE", date);
    }

    @Test
    void summaryMathWithIncomeOtherPlansBoundaryDatesParentRollupAndExactThresholds() throws SQLException {
        Person admin = api.newPerson("sum");
        String gid = api.createGroup(admin, "Sum family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 10000).path("id").asText();
        String otherPlan = api.createPlan(admin, gid, 2026, 10, 10000).path("id").asText();
        alloc(admin, gid, plan, GROCERIES, 1000, 80);
        alloc(admin, gid, plan, FUEL, 2000, 75);
        alloc(admin, gid, plan, DINING, 500, 90);
        alloc(admin, gid, plan, ENTERTAINMENT, 100, 80);
        alloc(admin, gid, plan, HEALTH, 100, 80);
        alloc(admin, gid, plan, EDUCATION, 100, 80);

        spend(plan, GROCERIES, admin, "699.99", "2026-11-10");
        spend(plan, MILK, admin, "100.00", "2026-11-11");            // child rolls up into the Groceries row
        spend(plan, FUEL, admin, "1000.00", "2026-11-12");
        spend(plan, FUEL, admin, "500.00", "2026-11-13");            // exactly 75 percent of 2000
        spend(plan, TRANSPORT, admin, "300.00", "2026-11-14");       // parent's own spend: not in the Fuel row
        spend(plan, DINING, admin, "200.00", "2026-11-01");          // first day counts
        spend(plan, DINING, admin, "250.00", "2026-11-30");          // last day counts, exactly 90 percent of 500
        spend(plan, DINING, admin, "999.00", "2026-10-31");          // day before the period
        spend(plan, DINING, admin, "999.00", "2026-12-01");          // day after the period
        spend(plan, ENTERTAINMENT, admin, "100.00", "2026-11-15");   // exactly 100 percent: NEARING, not OVER
        spend(plan, HEALTH, admin, "100.01", "2026-11-16");          // over by one paisa
        spend(plan, null, admin, "50.00", "2026-11-17");             // no category: only in the total
        api.insertTransaction(plan, GROCERIES, admin.id(), "5000", "INCOME", "2026-11-18");        // income ignored
        api.insertTransaction(otherPlan, GROCERIES, admin.id(), "777", "EXPENSE", "2026-10-18");   // other month (other plan): outside the period, ignored

        JsonNode s = summary(admin, gid, plan);
        assertThat(s.path("totalAmount").decimalValue()).isEqualByComparingTo("10000");
        assertThat(s.path("allocatedAmount").decimalValue()).isEqualByComparingTo("3800");
        assertThat(s.path("unallocatedAmount").decimalValue()).isEqualByComparingTo("6200");
        assertThat(s.path("spentAmount").decimalValue()).isEqualByComparingTo("3300.00");
        assertThat(s.path("remainingAmount").decimalValue()).isEqualByComparingTo("6700.00");
        assertThat(s.path("percentUsed").decimalValue()).isEqualByComparingTo("33.00");
        assertThat(s.path("status").asText()).isEqualTo("OK");
        assertThat(s.path("spentOutsideAllocations").decimalValue()).isEqualByComparingTo("350.00");
        assertThat(s.path("plan").path("id").asText()).isEqualTo(plan);
        assertThat(s.path("categories")).hasSize(6);

        JsonNode g = row(s, GROCERIES);
        assertThat(g.path("spentAmount").decimalValue()).isEqualByComparingTo("799.99");
        assertThat(g.path("remainingAmount").decimalValue()).isEqualByComparingTo("200.01");
        assertThat(g.path("percentUsed").decimalValue()).isEqualByComparingTo("80.00"); // 79.999 rounds to 80.00 ...
        assertThat(g.path("status").asText()).isEqualTo("OK");                           // ... but 79.999 < 80 is OK
        assertThat(g.path("alertThresholdPct").asInt()).isEqualTo(80);
        assertThat(g.path("categoryName").asText()).isEqualTo("Groceries");

        JsonNode f = row(s, FUEL);
        assertThat(f.path("spentAmount").decimalValue()).isEqualByComparingTo("1500");
        assertThat(f.path("percentUsed").decimalValue()).isEqualByComparingTo("75.00");
        assertThat(f.path("status").asText()).isEqualTo("NEARING");
        assertThat(f.path("parentCategoryId").asText()).isEqualTo(TRANSPORT);

        JsonNode d = row(s, DINING);
        assertThat(d.path("spentAmount").decimalValue()).isEqualByComparingTo("450");
        assertThat(d.path("status").asText()).isEqualTo("NEARING");
        assertThat(d.path("alertThresholdPct").asInt()).isEqualTo(90);

        JsonNode e = row(s, ENTERTAINMENT);
        assertThat(e.path("percentUsed").decimalValue()).isEqualByComparingTo("100.00");
        assertThat(e.path("remainingAmount").decimalValue()).isEqualByComparingTo("0");
        assertThat(e.path("status").asText()).isEqualTo("NEARING");

        JsonNode h = row(s, HEALTH);
        assertThat(h.path("remainingAmount").decimalValue()).isEqualByComparingTo("-0.01");
        assertThat(h.path("status").asText()).isEqualTo("OVER");

        JsonNode edu = row(s, EDUCATION);
        assertThat(edu.path("spentAmount").decimalValue()).isEqualByComparingTo("0");
        assertThat(edu.path("status").asText()).isEqualTo("OK");
        // the October plan counts the group's October expenses by date (777 on 10-18 and 999 on 10-31), nothing from November
        JsonNode so = summary(admin, gid, otherPlan);
        assertThat(so.path("spentAmount").decimalValue()).isEqualByComparingTo("1776");
    }

    @Test
    void thresholdsExactlyAt75And80And90And100AreNearingAndJustBelowIsOk() throws SQLException {
        Person admin = api.newPerson("thr");
        String gid = api.createGroup(admin, "Thr family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 100000).path("id").asText();
        String[] cats = {GROCERIES, FUEL, DINING, ENTERTAINMENT, HEALTH, EDUCATION};
        int[] pcts = {75, 80, 90, 75, 80, 90};
        for (int i = 0; i < cats.length; i++) {
            alloc(admin, gid, plan, cats[i], 10000, pcts[i]);
        }
        // below threshold by one paisa -> OK; exactly at threshold -> NEARING
        spend(plan, cats[0], admin, "7499.99", "2026-11-05");
        spend(plan, cats[3], admin, "7500.00", "2026-11-05");
        spend(plan, cats[1], admin, "7999.99", "2026-11-05");
        spend(plan, cats[4], admin, "8000.00", "2026-11-05");
        spend(plan, cats[2], admin, "8999.99", "2026-11-05");
        spend(plan, cats[5], admin, "9000.00", "2026-11-05");
        JsonNode s = summary(admin, gid, plan);
        assertThat(row(s, cats[0]).path("status").asText()).isEqualTo("OK");
        assertThat(row(s, cats[3]).path("status").asText()).isEqualTo("NEARING");
        assertThat(row(s, cats[1]).path("status").asText()).isEqualTo("OK");
        assertThat(row(s, cats[4]).path("status").asText()).isEqualTo("NEARING");
        assertThat(row(s, cats[2]).path("status").asText()).isEqualTo("OK");
        assertThat(row(s, cats[5]).path("status").asText()).isEqualTo("NEARING");
        // 100.00 percent is NEARING, one paisa more is OVER
        spend(plan, cats[0], admin, "2500.01", "2026-11-06"); // 9999... -> 10000.00? 7499.99 + 2500.01 = 10000.00
        assertThat(row(summary(admin, gid, plan), cats[0]).path("status").asText()).isEqualTo("NEARING");
        spend(plan, cats[0], admin, "0.01", "2026-11-06");
        assertThat(row(summary(admin, gid, plan), cats[0]).path("status").asText()).isEqualTo("OVER");
        // changing the threshold through PATCH changes the status of the same spending
        var p = api.patch(allocs(gid, plan) + "/" + cats[1], body("alertThresholdPct", 75), admin);
        assertThat(p.statusCode()).isEqualTo(200);
        assertThat(row(summary(admin, gid, plan), cats[1]).path("status").asText()).isEqualTo("NEARING");
    }

    @Test
    void planLevelPercentStatusAndZeroTotal() throws SQLException {
        Person admin = api.newPerson("planlvl");
        String gid = api.createGroup(admin, "Plan level", "FAMILY").path("id").asText();
        String zero = api.createPlan(admin, gid, 2026, 1, null).path("id").asText();
        JsonNode z = summary(admin, gid, zero);
        assertThat(z.path("percentUsed").isNull()).isTrue();
        assertThat(z.path("status").asText()).isEqualTo("OK");
        assertThat(z.path("categories")).isEmpty();
        assertThat(z.path("spentAmount").decimalValue()).isEqualByComparingTo("0");
        spend(zero, null, admin, "5", "2026-01-05");
        assertThat(summary(admin, gid, zero).path("status").asText()).isEqualTo("OVER");

        String plan = api.createPlan(admin, gid, 2026, 2, 1000).path("id").asText();
        spend(plan, DINING, admin, "799.99", "2026-02-02");
        assertThat(summary(admin, gid, plan).path("status").asText()).isEqualTo("OK");
        spend(plan, DINING, admin, "0.01", "2026-02-03");
        JsonNode eighty = summary(admin, gid, plan);
        assertThat(eighty.path("percentUsed").decimalValue()).isEqualByComparingTo("80.00");
        assertThat(eighty.path("status").asText()).isEqualTo("NEARING");
        spend(plan, DINING, admin, "200.00", "2026-02-04");
        assertThat(summary(admin, gid, plan).path("status").asText()).isEqualTo("NEARING"); // exactly 100
        spend(plan, DINING, admin, "0.01", "2026-02-05");
        JsonNode over = summary(admin, gid, plan);
        assertThat(over.path("status").asText()).isEqualTo("OVER");
        assertThat(over.path("remainingAmount").decimalValue()).isEqualByComparingTo("-0.01");
        assertThat(over.path("percentUsed").decimalValue()).isEqualByComparingTo("100.00");
    }

    @Test
    void categoryNamesIconsAndColoursAreTheGroupsEffectiveValues() {
        Person admin = api.newPerson("eff");
        String gid = api.createGroup(admin, "Eff family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 1000).path("id").asText();
        String own = api.createCategory(admin, gid, "Pets", "EXPENSE", null).path("id").asText();
        alloc(admin, gid, plan, GROCERIES, 100, 80);
        alloc(admin, gid, plan, own, 50, 80);
        var o = api.patch("/groups/" + gid + "/categories/" + GROCERIES, body("displayName", "Kirana", "icon", "home", "color", "#112233"), admin);
        assertThat(o.statusCode()).as(o.body()).isEqualTo(200);
        JsonNode s = summary(admin, gid, plan);
        assertThat(row(s, GROCERIES).path("categoryName").asText()).isEqualTo("Kirana");
        assertThat(row(s, GROCERIES).path("categoryIcon").asText()).isEqualTo("home");
        assertThat(row(s, GROCERIES).path("categoryColor").asText()).isEqualTo("#112233");
        assertThat(row(s, own).path("categoryName").asText()).isEqualTo("Pets");
        JsonNode list = PlansApi.data(api.get(allocs(gid, plan), admin)).path("allocations");
        boolean found = false;
        for (JsonNode a : list) {
            if (GROCERIES.equals(a.path("categoryId").asText())) {
                found = true;
                assertThat(a.path("categoryName").asText()).isEqualTo("Kirana");
            }
        }
        assertThat(found).isTrue();
        // another group still sees the shared name
        Person b = api.newPerson("eff-b");
        String gidB = api.personalGroupId(b);
        String planB = api.createPlan(b, gidB, 2026, 11, 1000).path("id").asText();
        alloc(b, gidB, planB, GROCERIES, 100, 80);
        assertThat(row(summary(b, gidB, planB), GROCERIES).path("categoryName").asText()).isEqualTo("Groceries");
    }

    @Test
    void currentResolvesTheActivePlanOfAMonthAnd404sWhenThereIsNone() {
        Person admin = api.newPerson("cur");
        String gid = api.createGroup(admin, "Cur family", "FAMILY").path("id").asText();
        String url = plans(gid) + "/current";
        var none = api.get(url + "?month=2026-05", admin);
        assertThat(none.statusCode()).isEqualTo(404);
        assertThat(PlansApi.json(none).path("message").asText()).isEqualTo("No plan for this month");
        assertThat(api.get(url, admin).statusCode()).isEqualTo(404); // default month, no plan

        String nov = api.createPlan(admin, gid, 2026, 5, 1000).path("id").asText();
        var ok = api.get(url + "?month=2026-05", admin);
        assertThat(ok.statusCode()).isEqualTo(200);
        assertThat(PlansApi.data(ok).path("plan").path("id").asText()).isEqualTo(nov);
        assertThat(api.get(url + "?month=2026-04", admin).statusCode()).isEqualTo(404);

        // default month = the current server month
        YearMonth now = YearMonth.now();
        if (now.getYear() >= 2020 && now.getYear() <= 2100) {
            String cur = api.createPlan(admin, gid, now.getYear(), now.getMonthValue(), 10).path("id").asText();
            assertThat(PlansApi.data(api.get(url, admin)).path("plan").path("id").asText()).isEqualTo(cur);
        }

        // archived plans are not current; restoring brings it back
        api.post(plans(gid) + "/" + nov + "/archive", null, admin);
        assertThat(api.get(url + "?month=2026-05", admin).statusCode()).isEqualTo(404);
        api.post(plans(gid) + "/" + nov + "/restore", null, admin);
        assertThat(api.get(url + "?month=2026-05", admin).statusCode()).isEqualTo(200);

        for (String bad : List.of("2026-13", "2026-1", "nov", "2019-12", "2101-01", "")) {
            if (bad.isEmpty()) {
                continue;
            }
            assertThat(api.get(url + "?month=" + bad, admin).statusCode()).as(bad).isEqualTo(400);
        }
    }

    @Test
    void summaryQueryCountDoesNotGrowWithAllocationsOrTransactions() throws SQLException {
        Person admin = api.newPerson("n1");
        String gid = api.createGroup(admin, "N1 family", "FAMILY").path("id").asText();
        String small = api.createPlan(admin, gid, 2026, 11, 100000).path("id").asText();
        String big = api.createPlan(admin, gid, 2026, 12, 100000).path("id").asText();
        alloc(admin, gid, small, GROCERIES, 100, 80);
        List<String> many = List.of(GROCERIES, systemId("expense.dining"), TRANSPORT, systemId("expense.utilities"),
                HEALTH, EDUCATION, systemId("expense.shopping"), ENTERTAINMENT, systemId("expense.travel"),
                systemId("expense.insurance"), systemId("expense.personal"), systemId("expense.other"));
        for (String c : many) {
            alloc(admin, gid, big, c, 100, 80);
            for (int i = 0; i < 5; i++) {
                spend(big, c, admin, "1.00", "2026-12-0" + (i + 1));
            }
        }
        SessionFactory sf = api.ctx.getBean(EntityManagerFactory.class).unwrap(SessionFactory.class);
        Statistics st = sf.getStatistics();
        summary(admin, gid, small); // warm up
        st.clear();
        summary(admin, gid, small);
        long smallCount = st.getPrepareStatementCount();
        st.clear();
        JsonNode s = summary(admin, gid, big);
        long bigCount = st.getPrepareStatementCount();
        assertThat(s.path("categories")).hasSize(12);
        assertThat(s.path("spentAmount").decimalValue()).isEqualByComparingTo("60");
        assertThat(bigCount).as("statements for 12 allocations and 60 transactions").isEqualTo(smallCount).isLessThanOrEqualTo(8);
    }

    @Test
    void summaryOfAnUnknownPlanIs404() {
        Person admin = api.newPerson("nf");
        String gid = api.createGroup(admin, "NF family", "FAMILY").path("id").asText();
        assertThat(api.get(plans(gid) + "/" + UUID.randomUUID() + "/summary", admin).statusCode()).isEqualTo(404);
    }
}
