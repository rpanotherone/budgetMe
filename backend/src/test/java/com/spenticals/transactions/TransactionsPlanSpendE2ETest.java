package com.spenticals.transactions;

import static com.spenticals.transactions.TransactionsApi.plans;
import static com.spenticals.transactions.TransactionsApi.systemId;
import static com.spenticals.transactions.TransactionsApi.txns;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.transactions.TransactionsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * Module 4 (plan summary spend) and module 5 together: the spend of a plan follows transactions created, edited and
 * soft-deleted through the API, and never counts deleted rows.
 */
class TransactionsPlanSpendE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final String MILK = systemId("expense.groceries.milk_dairy");
    private static final String FUEL = systemId("expense.transport.fuel");
    private static final String SALARY = systemId("income.salary");

    private static TransactionsApi api;

    @BeforeAll
    static void start() throws SQLException {
        api = TransactionsApi.start();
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
        return TransactionsApi.data(r);
    }

    private static JsonNode row(JsonNode summary, String categoryId) {
        for (JsonNode c : summary.path("categories")) {
            if (categoryId.equals(c.path("categoryId").asText())) {
                return c;
            }
        }
        throw new AssertionError("no row for " + categoryId);
    }

    @Test
    void planSpendMatchesAfterCreateEditMoveAndSoftDelete() {
        Person admin = api.newPerson("spend");
        String gid = api.createGroup(admin, "Spend family", "FAMILY").path("id").asText();
        String nov = api.createPlan(admin, gid, 2026, 11, 10000).path("id").asText();
        String dec = api.createPlan(admin, gid, 2026, 12, 10000).path("id").asText();
        api.putAllocation(admin, gid, nov, GROCERIES, 1000);
        api.putAllocation(admin, gid, nov, FUEL, 500);

        JsonNode g1 = api.expense(admin, gid, "100.00", GROCERIES, "2026-11-03", null);
        JsonNode g2 = api.expense(admin, gid, "50.00", MILK, "2026-11-04", null);        // child rolls up into Groceries
        JsonNode f1 = api.expense(admin, gid, "200.00", FUEL, "2026-11-05", null);
        api.income(admin, gid, "9999.00", SALARY, "2026-11-05", null);                  // income is never spend
        JsonNode other = api.expense(admin, gid, "70.00", GROCERIES, "2026-12-02", null); // December plan

        JsonNode s = summary(admin, gid, nov);
        assertThat(s.path("spentAmount").decimalValue()).isEqualByComparingTo("350.00");
        assertThat(row(s, GROCERIES).path("spentAmount").decimalValue()).isEqualByComparingTo("150.00");
        assertThat(row(s, FUEL).path("spentAmount").decimalValue()).isEqualByComparingTo("200.00");
        assertThat(summary(admin, gid, dec).path("spentAmount").decimalValue()).isEqualByComparingTo("70.00");

        // edit the amount
        api.patch(txns(gid) + "/" + g1.path("id").asText(), body("version", 0, "amount", "130.50"), admin);
        assertThat(summary(admin, gid, nov).path("spentAmount").decimalValue()).isEqualByComparingTo("380.50");

        // move a row to December: November loses it, December gains it
        api.patch(txns(gid) + "/" + f1.path("id").asText(), body("version", 0, "txnDate", "2026-12-10"), admin);
        assertThat(summary(admin, gid, nov).path("spentAmount").decimalValue()).isEqualByComparingTo("180.50");
        assertThat(summary(admin, gid, dec).path("spentAmount").decimalValue()).isEqualByComparingTo("270.00");

        // soft delete: spend drops and never counts the deleted row again
        assertThat(api.delete(txns(gid) + "/" + g2.path("id").asText(), admin).statusCode()).isEqualTo(200);
        JsonNode afterDelete = summary(admin, gid, nov);
        assertThat(afterDelete.path("spentAmount").decimalValue()).isEqualByComparingTo("130.50");
        assertThat(row(afterDelete, GROCERIES).path("spentAmount").decimalValue()).isEqualByComparingTo("130.50");
        assertThat(api.delete(txns(gid) + "/" + g1.path("id").asText(), admin).statusCode()).isEqualTo(200);
        assertThat(summary(admin, gid, nov).path("spentAmount").decimalValue()).isEqualByComparingTo("0");
        assertThat(api.delete(txns(gid) + "/" + other.path("id").asText(), admin).statusCode()).isEqualTo(200);
        assertThat(summary(admin, gid, dec).path("spentAmount").decimalValue()).isEqualByComparingTo("200.00");

        // the transactions summary and the plan summary agree on the same month
        JsonNode t = TransactionsApi.data(api.get(txns(gid) + "/summary?from=2026-12-01&to=2026-12-31", admin));
        assertThat(t.path("totals").path("expense").decimalValue()).isEqualByComparingTo("200.00");
    }

    @Test
    void aDeletedRowStillBlocksPlanDeletionBecauseOfTheForeignKeyButNeverCountsAsSpend() {
        Person admin = api.newPerson("spend-del");
        String gid = api.createGroup(admin, "Spend del", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 1000).path("id").asText();
        JsonNode t = api.expense(admin, gid, "10.00", GROCERIES, "2026-11-03", null);
        api.delete(txns(gid) + "/" + t.path("id").asText(), admin);
        assertThat(summary(admin, gid, plan).path("spentAmount").decimalValue()).isEqualByComparingTo("0");
        var del = api.delete(plans(gid) + "/" + plan, admin);
        assertThat(del.statusCode()).isEqualTo(409); // plans keep the rule "has transactions, archive instead" (soft-deleted rows included)
    }

    private static java.math.BigDecimal spent(Person p, String gid, String plan) {
        return summary(p, gid, plan).path("spentAmount").decimalValue();
    }

    @Test
    void expenseWrittenBeforeThePlanExistsIsCountedWhenThePlanIsCreated() {
        Person admin = api.newPerson("spend-pre");
        String gid = api.createGroup(admin, "Spend pre", "FAMILY").path("id").asText();
        JsonNode t = api.expense(admin, gid, "120.00", GROCERIES, "2026-11-05", null);
        assertThat(t.path("planId").isNull()).isTrue(); // no plan, so no link
        String plan = api.createPlan(admin, gid, 2026, 11, 5000).path("id").asText();
        api.putAllocation(admin, gid, plan, GROCERIES, 1000);
        JsonNode s = summary(admin, gid, plan);
        assertThat(s.path("spentAmount").decimalValue()).isEqualByComparingTo("120.00");
        assertThat(row(s, GROCERIES).path("spentAmount").decimalValue()).isEqualByComparingTo("120.00");
    }

    @Test
    void archivedPlanThenNewPlanSameMonthCountsTheFirstPlansExpenses() {
        Person admin = api.newPerson("spend-arch");
        String gid = api.createGroup(admin, "Spend arch", "FAMILY").path("id").asText();
        String a = api.createPlan(admin, gid, 2026, 11, 5000).path("id").asText();
        api.expense(admin, gid, "100.00", GROCERIES, "2026-11-03", null); // linked to A
        assertThat(api.post(plans(gid) + "/" + a + "/archive", null, admin).statusCode()).isEqualTo(200);
        api.expense(admin, gid, "40.00", FUEL, "2026-11-04", null);        // written while no plan is active, unlinked
        String b = api.createPlan(admin, gid, 2026, 11, 6000).path("id").asText();
        api.putAllocation(admin, gid, b, GROCERIES, 1000);
        JsonNode s = summary(admin, gid, b);
        assertThat(s.path("spentAmount").decimalValue()).isEqualByComparingTo("140.00");
        assertThat(row(s, GROCERIES).path("spentAmount").decimalValue()).isEqualByComparingTo("100.00");
        assertThat(s.path("spentOutsideAllocations").decimalValue()).isEqualByComparingTo("40.00");
    }

    @Test
    void softDeletedRowsAreExcludedEvenWhenThePlanLinkIsMissing() {
        Person admin = api.newPerson("spend-sd");
        String gid = api.createGroup(admin, "Spend sd", "FAMILY").path("id").asText();
        JsonNode t = api.expense(admin, gid, "80.00", GROCERIES, "2026-11-05", null);
        api.expense(admin, gid, "20.00", GROCERIES, "2026-11-06", null);
        String plan = api.createPlan(admin, gid, 2026, 11, 5000).path("id").asText();
        assertThat(spent(admin, gid, plan)).isEqualByComparingTo("100.00");
        assertThat(api.delete(txns(gid) + "/" + t.path("id").asText(), admin).statusCode()).isEqualTo(200);
        assertThat(spent(admin, gid, plan)).isEqualByComparingTo("20.00");
    }

    @Test
    void anotherGroupsExpensesAreNeverCounted() {
        Person admin = api.newPerson("spend-g1");
        Person other = api.newPerson("spend-g2");
        String g1 = api.createGroup(admin, "Spend g1", "FAMILY").path("id").asText();
        String g2 = api.createGroup(other, "Spend g2", "FAMILY").path("id").asText();
        String p1 = api.createPlan(admin, g1, 2026, 11, 5000).path("id").asText();
        api.createPlan(other, g2, 2026, 11, 5000);
        api.expense(admin, g1, "30.00", GROCERIES, "2026-11-05", null);
        api.expense(other, g2, "999.00", GROCERIES, "2026-11-05", null);
        assertThat(spent(admin, g1, p1)).isEqualByComparingTo("30.00");
    }
}
