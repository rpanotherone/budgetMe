package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.plans.PlansApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import jakarta.persistence.EntityManagerFactory;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.time.YearMonth;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.hibernate.SessionFactory;
import org.hibernate.stat.Statistics;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * GET /groups/{gid}/dashboard on the real app and Postgres. Lives in the plans package to reuse {@link PlansApi}
 * (boot, people, groups, plans, direct transaction fixtures).
 */
class HomeDashboardE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final String MILK = systemId("expense.groceries.milk_dairy");
    private static final String TRANSPORT = systemId("expense.transport");
    private static final String FUEL = systemId("expense.transport.fuel");
    private static final String DINING = systemId("expense.dining");
    private static final String SALARY = systemId("income.salary");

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

    private static String dash(String gid) {
        return "/groups/" + gid + "/dashboard";
    }

    private static JsonNode dashboard(Person p, String gid, String month) {
        var r = api.get(dash(gid) + (month == null ? "" : "?month=" + month), p);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        assertThat(PlansApi.json(r).path("success").asBoolean()).isTrue();
        return PlansApi.data(r);
    }

    /** A transaction row without a plan link (fixture), identified by its description. */
    private static void txn(String gid, String category, Person by, String amount, String type, String date, String desc)
            throws SQLException {
        api.exec("insert into transactions(group_id, category_id, user_id, amount, type, txn_date, description) "
                + "values (?::uuid, ?::uuid, ?::uuid, ?::numeric, ?::txn_type, ?::date, ?)",
                gid, category, by.id(), amount, type, date, desc);
    }

    private static void alloc(Person p, String gid, String plan, String category, Object amount, int pct) {
        var r = api.call("PUT", PlansApi.allocs(gid, plan) + "/" + category,
                Map.of("amount", amount, "alertThresholdPct", pct), p.token());
        assertThat(r.statusCode()).as(r.body()).isIn(200, 201);
    }

    private static JsonNode byName(JsonNode list, String name) {
        for (JsonNode n : list) {
            if (name.equals(n.path("categoryName").asText())) {
                return n;
            }
        }
        throw new AssertionError("no " + name + " in " + list);
    }

    @Test
    void fullDashboardWithRollupAlertsRecentAndExclusions() throws SQLException {
        Person admin = api.newPerson("home");
        String gid = api.createGroup(admin, "Home family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 10000).path("id").asText();
        alloc(admin, gid, plan, GROCERIES, 1000, 80);
        alloc(admin, gid, plan, DINING, 500, 90);

        txn(gid, GROCERIES, admin, "700.00", "EXPENSE", "2026-11-02", "g1");
        txn(gid, MILK, admin, "150.00", "EXPENSE", "2026-11-03", "milk");      // child: rolls into Groceries
        txn(gid, DINING, admin, "600.00", "EXPENSE", "2026-11-04", "dine");    // over its 500
        txn(gid, FUEL, admin, "200.00", "EXPENSE", "2026-11-05", "fuel");
        txn(gid, TRANSPORT, admin, "100.00", "EXPENSE", "2026-11-06", "bus");  // Transport = 300, not allocated
        txn(gid, null, admin, "50.00", "EXPENSE", "2026-11-07", "nocat");      // only in totals
        txn(gid, SALARY, admin, "5000.00", "INCOME", "2026-11-01", "pay");
        txn(gid, DINING, admin, "999.00", "EXPENSE", "2026-10-31", "oct");     // outside the month
        txn(gid, DINING, admin, "777.00", "EXPENSE", "2026-12-01", "dec");     // outside the month
        txn(gid, DINING, admin, "5000.00", "EXPENSE", "2026-11-08", "gone");   // soft-deleted below
        api.exec("update transactions set deleted_at = now(), deleted_by = ?::uuid where description = 'gone' and group_id = ?::uuid",
                admin.id(), gid);

        JsonNode d = dashboard(admin, gid, "2026-11");
        assertThat(d.path("month").asText()).isEqualTo("2026-11");
        assertThat(d.path("totals").path("expense").decimalValue()).isEqualByComparingTo("1800.00");
        assertThat(d.path("totals").path("income").decimalValue()).isEqualByComparingTo("5000.00");
        assertThat(d.path("totals").path("net").decimalValue()).isEqualByComparingTo("3200.00");

        JsonNode b = d.path("budget");
        assertThat(b.path("planId").asText()).isEqualTo(plan);
        assertThat(b.path("totalAmount").decimalValue()).isEqualByComparingTo("10000");
        assertThat(b.path("spentAmount").decimalValue()).isEqualByComparingTo("1800.00");
        assertThat(b.path("remainingAmount").decimalValue()).isEqualByComparingTo("8200.00");
        assertThat(b.path("percentUsed").decimalValue()).isEqualByComparingTo("18.00");
        assertThat(b.path("status").asText()).isEqualTo("OK");

        JsonNode top = d.path("topCategories");
        assertThat(top).hasSize(3); // uncategorised is not a category
        assertThat(top.get(0).path("categoryName").asText()).isEqualTo("Groceries");
        assertThat(top.get(0).path("spentAmount").decimalValue()).isEqualByComparingTo("850.00");
        assertThat(top.get(0).path("allocatedAmount").decimalValue()).isEqualByComparingTo("1000");
        assertThat(top.get(0).path("percentUsed").decimalValue()).isEqualByComparingTo("85.00");
        assertThat(top.get(0).path("status").asText()).isEqualTo("NEARING");
        assertThat(top.get(1).path("categoryName").asText()).isEqualTo("Dining out");
        assertThat(top.get(1).path("spentAmount").decimalValue()).isEqualByComparingTo("600.00");
        assertThat(top.get(1).path("status").asText()).isEqualTo("OVER");
        JsonNode transport = top.get(2);
        assertThat(transport.path("categoryId").asText()).isEqualTo(TRANSPORT);
        assertThat(transport.path("spentAmount").decimalValue()).isEqualByComparingTo("300.00");
        assertThat(transport.path("allocatedAmount").isNull()).isTrue();
        assertThat(transport.path("status").isNull()).isTrue();
        assertThat(transport.path("percentUsed").isNull()).isTrue();

        JsonNode alerts = d.path("alerts");
        assertThat(alerts).hasSize(2);
        assertThat(alerts.get(0).path("categoryName").asText()).isEqualTo("Dining out");
        assertThat(alerts.get(0).path("status").asText()).isEqualTo("OVER");
        assertThat(alerts.get(0).path("spentAmount").decimalValue()).isEqualByComparingTo("600.00");
        assertThat(alerts.get(0).path("allocatedAmount").decimalValue()).isEqualByComparingTo("500");
        assertThat(alerts.get(0).path("alertThresholdPct").asInt()).isEqualTo(90);
        assertThat(alerts.get(1).path("categoryName").asText()).isEqualTo("Groceries");
        assertThat(alerts.get(1).path("status").asText()).isEqualTo("NEARING");
        assertThat(alerts.get(1).path("alertThresholdPct").asInt()).isEqualTo(80);

        // recent: last 5 live rows of any month, newest first; the soft-deleted row is never listed
        JsonNode recent = d.path("recent");
        assertThat(recent).hasSize(5);
        assertThat(recent.get(0).path("description").asText()).isEqualTo("dec");
        assertThat(recent.get(1).path("description").asText()).isEqualTo("nocat");
        assertThat(recent.get(1).path("categoryName").asText()).isEqualTo("Uncategorised");
        for (JsonNode t : recent) {
            assertThat(t.path("description").asText()).isNotEqualTo("gone");
            assertThat(t.path("createdBy").path("name").asText()).isEqualTo("Person home");
            assertThat(t.path("createdBy").has("email")).isFalse();
            assertThat(t.path("canModify").asBoolean()).isTrue();
        }
        assertThat(recent.get(2).path("categoryName").asText()).isEqualTo("Transport");
    }

    @Test
    void viewerCanReadAndCannotModify() throws SQLException {
        Person admin = api.newPerson("home-a");
        Person viewer = api.newPerson("home-v");
        var group = api.createGroup(admin, "Viewer family", "FAMILY");
        api.addMember(admin, group, viewer, "VIEWER");
        String gid = group.path("id").asText();
        txn(gid, GROCERIES, admin, "10.00", "EXPENSE", "2026-11-02", "x");

        JsonNode d = dashboard(viewer, gid, "2026-11");
        assertThat(d.path("totals").path("expense").decimalValue()).isEqualByComparingTo("10.00");
        assertThat(d.path("recent")).hasSize(1);
        assertThat(d.path("recent").get(0).path("canModify").asBoolean()).isFalse();
    }

    @Test
    void monthWithoutAPlanHasNullBudgetAndNoAlertsButStillTotals() throws SQLException {
        Person admin = api.newPerson("home-np");
        String gid = api.createGroup(admin, "No plan family", "FAMILY").path("id").asText();
        api.createPlan(admin, gid, 2026, 10, 1000); // a plan of ANOTHER month does not count
        txn(gid, GROCERIES, admin, "40.00", "EXPENSE", "2026-11-02", "n1");
        txn(gid, SALARY, admin, "100.00", "INCOME", "2026-11-03", "n2");

        JsonNode d = dashboard(admin, gid, "2026-11");
        assertThat(d.has("budget")).isTrue();
        assertThat(d.path("budget").isNull()).isTrue();
        assertThat(d.path("alerts")).isEmpty();
        assertThat(d.path("totals").path("net").decimalValue()).isEqualByComparingTo("60.00");
        assertThat(d.path("topCategories")).hasSize(1);
        assertThat(d.path("topCategories").get(0).path("allocatedAmount").isNull()).isTrue();
    }

    @Test
    void archivedPlanDoesNotCountAndAnEmptyMonthIsAllZeros() {
        Person admin = api.newPerson("home-ar");
        String gid = api.createGroup(admin, "Archive family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 3, 1000).path("id").asText();
        assertThat(api.post(PlansApi.plans(gid) + "/" + plan + "/archive", null, admin).statusCode()).isEqualTo(200);
        JsonNode d = dashboard(admin, gid, "2026-03");
        assertThat(d.path("budget").isNull()).isTrue();
        assertThat(d.path("totals").path("income").decimalValue()).isEqualByComparingTo("0");
        assertThat(d.path("totals").path("expense").decimalValue()).isEqualByComparingTo("0");
        assertThat(d.path("totals").path("net").decimalValue()).isEqualByComparingTo("0");
        assertThat(d.path("topCategories")).isEmpty();
        assertThat(d.path("recent")).isEmpty();
        assertThat(d.path("alerts")).isEmpty();
    }

    @Test
    void softDeletingATransactionRemovesItFromEveryBlock() throws SQLException {
        Person admin = api.newPerson("home-sd");
        String gid = api.createGroup(admin, "SD family", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 1000).path("id").asText();
        alloc(admin, gid, plan, GROCERIES, 100, 80);
        txn(gid, GROCERIES, admin, "95.00", "EXPENSE", "2026-11-02", "keep-or-lose");
        JsonNode before = dashboard(admin, gid, "2026-11");
        assertThat(before.path("alerts")).hasSize(1);
        assertThat(before.path("recent")).hasSize(1);

        api.exec("update transactions set deleted_at = now(), deleted_by = ?::uuid where group_id = ?::uuid",
                admin.id(), gid);
        JsonNode after = dashboard(admin, gid, "2026-11");
        assertThat(after.path("alerts")).isEmpty();
        assertThat(after.path("recent")).isEmpty();
        assertThat(after.path("topCategories")).isEmpty();
        assertThat(after.path("totals").path("expense").decimalValue()).isEqualByComparingTo("0");
        assertThat(after.path("budget").path("spentAmount").decimalValue()).isEqualByComparingTo("0");
    }

    @Test
    void monthDefaultsToTheCurrentServerMonthAndIsValidated() {
        Person admin = api.newPerson("home-m");
        String gid = api.createGroup(admin, "Month family", "FAMILY").path("id").asText();
        assertThat(dashboard(admin, gid, null).path("month").asText()).isEqualTo(YearMonth.now().toString());
        for (String bad : List.of("2026-13", "2026-1", "nov", "2019-12", "2101-01")) {
            var r = api.get(dash(gid) + "?month=" + bad, admin);
            assertThat(r.statusCode()).as(bad).isEqualTo(400);
        }
    }

    @Test
    void outsidersGetTheSame404AsForAGhostGroupAndNothingLeaks() throws SQLException {
        Person a = api.newPerson("home-t-a");
        Person b = api.newPerson("home-t-b");
        String gid = api.createGroup(a, "A family", "FAMILY").path("id").asText();
        txn(gid, GROCERIES, a, "10.00", "EXPENSE", "2026-11-02", "secret");

        var outsider = api.get(dash(gid) + "?month=2026-11", b);
        var ghost = api.get(dash(UUID.randomUUID().toString()) + "?month=2026-11", b);
        assertThat(outsider.statusCode()).isEqualTo(404);
        assertThat(ghost.statusCode()).isEqualTo(404);
        assertThat(PlansApi.json(outsider).path("message").asText()).isEqualTo("Group not found")
                .isEqualTo(PlansApi.json(ghost).path("message").asText());
        assertThat(outsider.body()).doesNotContain("secret");
        // B's own dashboard is empty: A's rows never leak across tenants
        String own = api.personalGroupId(b);
        JsonNode mine = dashboard(b, own, "2026-11");
        assertThat(mine.path("recent")).isEmpty();
        assertThat(mine.path("totals").path("expense").decimalValue()).isEqualByComparingTo("0");
    }

    @Test
    void requiresAuthentication() throws Exception {
        var r = HttpClient.newHttpClient().send(
                HttpRequest.newBuilder(URI.create(api.base() + dash(UUID.randomUUID().toString()))).GET().build(),
                HttpResponse.BodyHandlers.ofString());
        assertThat(r.statusCode()).isEqualTo(401);
    }

    @Test
    void statementCountDoesNotGrowWithDataAndHasNoNPlusOne() throws SQLException {
        Person admin = api.newPerson("home-n1");
        String small = api.createGroup(admin, "Small", "FAMILY").path("id").asText();
        String big = api.createGroup(admin, "Big", "FAMILY").path("id").asText();
        String smallPlan = api.createPlan(admin, small, 2026, 11, 10000).path("id").asText();
        alloc(admin, small, smallPlan, GROCERIES, 100, 80);
        txn(small, GROCERIES, admin, "1.00", "EXPENSE", "2026-11-02", "s");

        String bigPlan = api.createPlan(admin, big, 2026, 11, 100000).path("id").asText();
        List<String> many = List.of(GROCERIES, MILK, systemId("expense.dining"), TRANSPORT, FUEL, systemId("expense.utilities"),
                systemId("expense.health"), systemId("expense.education"), systemId("expense.shopping"),
                systemId("expense.entertainment"), systemId("expense.travel"), systemId("expense.insurance"));
        for (String c : many) {
            if (!c.equals(MILK) && !c.equals(FUEL)) { // children of a budgeted parent cannot be allocated too
                alloc(admin, big, bigPlan, c, 100, 80);
            }
            for (int i = 0; i < 6; i++) {
                txn(big, c, admin, "1.00", "EXPENSE", "2026-11-0" + (i + 1), "b" + i);
            }
        }
        SessionFactory sf = api.ctx.getBean(EntityManagerFactory.class).unwrap(SessionFactory.class);
        Statistics st = sf.getStatistics();
        dashboard(admin, small, "2026-11"); // warm up
        st.clear();
        dashboard(admin, small, "2026-11");
        long smallCount = st.getPrepareStatementCount();
        st.clear();
        JsonNode d = dashboard(admin, big, "2026-11");
        long bigCount = st.getPrepareStatementCount();
        assertThat(d.path("recent")).hasSize(5);
        assertThat(d.path("topCategories")).hasSize(5);
        assertThat(d.path("totals").path("expense").decimalValue()).isEqualByComparingTo("72");
        assertThat(bigCount).as("statements for 12 categories and 72 transactions").isEqualTo(smallCount)
                .isLessThanOrEqualTo(12);
    }
}
