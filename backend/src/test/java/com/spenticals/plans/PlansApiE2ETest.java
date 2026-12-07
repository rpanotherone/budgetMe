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
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Plans and allocations end to end: real app, real Postgres (scratch DB), every endpoint and rule of modules 3 and 4. */
class PlansApiE2ETest {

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

    private record Family(Person admin, Person editor, Person viewer, JsonNode group, String gid) {
    }

    private static Family family(String tag) {
        Person admin = api.newPerson(tag + "-a");
        Person editor = api.newPerson(tag + "-e");
        Person viewer = api.newPerson(tag + "-v");
        JsonNode g = api.createGroup(admin, tag + " family", "FAMILY");
        api.addMember(admin, g, editor, "EDITOR");
        api.addMember(admin, g, viewer, "VIEWER");
        return new Family(admin, editor, viewer, g, g.path("id").asText());
    }

    private static Map<String, Object> body(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put((String) kv[i], kv[i + 1]);
        }
        return m;
    }

    private static void assertFailure(HttpResponse<String> r, int status) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(status);
        JsonNode b = PlansApi.json(r);
        assertThat(b.path("success").asBoolean(true)).isFalse();
        assertThat(b.path("message").asText()).isNotBlank();
        assertThat(b.path("data").isNull()).isTrue();
    }

    private static String message(HttpResponse<String> r) {
        return PlansApi.json(r).path("message").asText();
    }

    private static JsonNode data(HttpResponse<String> r) {
        return PlansApi.data(r);
    }

    private static HttpResponse<String> create(Family f, Person who, Object... kv) {
        return api.post(plans(f.gid()), body(kv), who);
    }

    // ---- create / get -------------------------------------------------------------------------------------------------

    @Test
    void createsAMonthlyPlanWithServerComputedDatesAndDefaultName() {
        Family f = family("create");
        var r = create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 50000);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        JsonNode p = data(r);
        assertThat(p.path("name").asText()).isEqualTo("November 2026 budget");
        assertThat(p.path("currency").asText()).isEqualTo("INR");
        assertThat(p.path("periodType").asText()).isEqualTo("MONTHLY");
        assertThat(p.path("period").asText()).isEqualTo("2026-11");
        assertThat(p.path("startDate").asText()).isEqualTo("2026-11-01");
        assertThat(p.path("endDate").asText()).isEqualTo("2026-11-30");
        assertThat(p.path("totalAmount").decimalValue()).isEqualByComparingTo("50000");
        assertThat(p.path("allocatedAmount").decimalValue()).isEqualByComparingTo("0");
        assertThat(p.path("unallocatedAmount").decimalValue()).isEqualByComparingTo("50000");
        assertThat(p.path("allocationCount").asInt()).isZero();
        assertThat(p.path("archived").asBoolean(true)).isFalse();
        assertThat(p.path("groupId").asText()).isEqualTo(f.gid());
        assertThat(p.has("copiedAllocations")).isFalse();

        var got = api.get(plans(f.gid()) + "/" + p.path("id").asText(), f.viewer());
        assertThat(got.statusCode()).isEqualTo(200);
        assertThat(data(got).path("id").asText()).isEqualTo(p.path("id").asText());
    }

    @Test
    void leapFebruaryAndDecemberEndDatesAreRight() {
        Family f = family("dates");
        assertThat(data(create(f, f.admin(), "year", 2028, "month", 2)).path("endDate").asText()).isEqualTo("2028-02-29");
        assertThat(data(create(f, f.admin(), "year", 2027, "month", 2)).path("endDate").asText()).isEqualTo("2027-02-28");
        assertThat(data(create(f, f.admin(), "year", 2026, "month", 12)).path("endDate").asText()).isEqualTo("2026-12-31");
    }

    @Test
    void totalDefaultsToZeroAndCustomNameIsKept() {
        Family f = family("name");
        JsonNode p = data(create(f, f.admin(), "year", 2026, "month", 3, "name", "  Holi month  "));
        assertThat(p.path("name").asText()).isEqualTo("Holi month");
        assertThat(p.path("totalAmount").decimalValue()).isEqualByComparingTo("0");
    }

    @Test
    void validationErrorsAre400WithClearMessages() {
        Family f = family("valid");
        assertThat(message(create(f, f.admin(), "year", 2019, "month", 12))).contains("2020-01");
        assertFailure(create(f, f.admin(), "year", 2019, "month", 12), 400);
        assertFailure(create(f, f.admin(), "year", 2101, "month", 1), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 13), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 0), 400);
        assertFailure(create(f, f.admin(), "month", 5), 400);
        assertThat(message(create(f, f.admin(), "year", 2026, "month", 5, "periodType", "YEARLY"))).contains("MONTHLY");
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "periodType", "CUSTOM"), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "periodType", "bogus"), 400);
        assertThat(message(create(f, f.admin(), "year", 2026, "month", 5, "currency", "USD"))).contains("INR");
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "totalAmount", -1), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "totalAmount", "12.345"), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "totalAmount", 100000001), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "name", "x".repeat(101)), 400);
        assertFailure(create(f, f.admin(), "year", 2026, "month", 5, "name", "bad\u0000name"), 400);
        assertFailure(api.post(plans(f.gid()), "{not json", f.admin()), 400);
        // nothing was created by any failed attempt
        assertThat(data(api.get(plans(f.gid()) + "?includeArchived=true", f.admin()))).isEmpty();
        // the boundaries are accepted
        assertThat(create(f, f.admin(), "year", 2020, "month", 1).statusCode()).isEqualTo(201);
        assertThat(create(f, f.admin(), "year", 2100, "month", 12, "totalAmount", "100000000.00").statusCode()).isEqualTo(201);
        assertThat(create(f, f.admin(), "year", 2026, "month", 5, "currency", "inr", "periodType", "monthly").statusCode())
                .isEqualTo(201);
    }

    @Test
    void secondActivePlanForTheSameMonthIs409AndArchivingFreesTheMonth() {
        Family f = family("month");
        JsonNode first = data(create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 100));
        var dup = create(f, f.editor(), "year", 2026, "month", 11);
        assertFailure(dup, 409);
        assertThat(message(dup)).contains("already has a plan");
        // another month and another group are unaffected
        assertThat(create(f, f.admin(), "year", 2026, "month", 12).statusCode()).isEqualTo(201);
        Family other = family("month2");
        assertThat(create(other, other.admin(), "year", 2026, "month", 11).statusCode()).isEqualTo(201);

        String id = first.path("id").asText();
        var arch = api.post(plans(f.gid()) + "/" + id + "/archive", null, f.admin());
        assertThat(arch.statusCode()).isEqualTo(200);
        assertThat(data(arch).path("archived").asBoolean()).isTrue();
        var again = create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 200);
        assertThat(again.statusCode()).isEqualTo(201);
        // restoring the archived one now collides with the new active plan
        assertFailure(api.post(plans(f.gid()) + "/" + id + "/restore", null, f.admin()), 409);
        // archive the new one, then restore works
        api.post(plans(f.gid()) + "/" + data(again).path("id").asText() + "/archive", null, f.admin());
        var restored = api.post(plans(f.gid()) + "/" + id + "/restore", null, f.admin());
        assertThat(restored.statusCode()).as(restored.body()).isEqualTo(200);
        assertThat(data(restored).path("archived").asBoolean(true)).isFalse();
    }

    @Test
    void archiveAndRestoreAreIdempotent() {
        Family f = family("idem");
        String id = data(create(f, f.admin(), "year", 2026, "month", 4)).path("id").asText();
        assertThat(api.post(plans(f.gid()) + "/" + id + "/restore", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.post(plans(f.gid()) + "/" + id + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.post(plans(f.gid()) + "/" + id + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.post(plans(f.gid()) + "/" + id + "/restore", null, f.admin()).statusCode()).isEqualTo(200);
    }

    // ---- list ---------------------------------------------------------------------------------------------------------

    @Test
    void listFiltersByMonthAndArchivedAndShowsAllocationTotals() {
        Family f = family("list");
        JsonNode nov = data(create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 1000));
        JsonNode oct = data(create(f, f.admin(), "year", 2026, "month", 10, "totalAmount", 500));
        JsonNode sep = data(create(f, f.admin(), "year", 2026, "month", 9));
        api.putAllocation(f.admin(), f.gid(), nov.path("id").asText(), GROCERIES, 300);
        api.post(plans(f.gid()) + "/" + sep.path("id").asText() + "/archive", null, f.admin());

        JsonNode all = data(api.get(plans(f.gid()), f.viewer()));
        assertThat(all).hasSize(2);
        assertThat(all.get(0).path("period").asText()).isEqualTo("2026-11"); // newest month first
        assertThat(all.get(0).path("allocatedAmount").decimalValue()).isEqualByComparingTo("300");
        assertThat(all.get(0).path("unallocatedAmount").decimalValue()).isEqualByComparingTo("700");
        assertThat(all.get(0).path("allocationCount").asInt()).isEqualTo(1);
        assertThat(all.get(1).path("period").asText()).isEqualTo("2026-10");

        assertThat(data(api.get(plans(f.gid()) + "?includeArchived=true", f.viewer()))).hasSize(3);
        JsonNode oneMonth = data(api.get(plans(f.gid()) + "?month=2026-10", f.viewer()));
        assertThat(oneMonth).hasSize(1);
        assertThat(oneMonth.get(0).path("id").asText()).isEqualTo(oct.path("id").asText());
        assertThat(data(api.get(plans(f.gid()) + "?month=2026-09", f.viewer()))).isEmpty();
        assertThat(data(api.get(plans(f.gid()) + "?month=2026-09&includeArchived=true", f.viewer()))).hasSize(1);
        assertFailure(api.get(plans(f.gid()) + "?month=2026-9", f.viewer()), 400);
        assertFailure(api.get(plans(f.gid()) + "?month=nov", f.viewer()), 400);
        assertFailure(api.get(plans(f.gid()) + "?month=2019-12", f.viewer()), 400);
    }

    // ---- update -------------------------------------------------------------------------------------------------------

    @Test
    void patchChangesNameAndTotalButTotalCannotGoBelowAllocated() {
        Family f = family("patch");
        String id = data(create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 1000)).path("id").asText();
        String url = plans(f.gid()) + "/" + id;
        api.putAllocation(f.admin(), f.gid(), id, GROCERIES, 600);

        var r = api.patch(url, body("name", "Diwali budget", "totalAmount", 2000), f.editor());
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        assertThat(data(r).path("name").asText()).isEqualTo("Diwali budget");
        assertThat(data(r).path("totalAmount").decimalValue()).isEqualByComparingTo("2000");
        assertThat(data(r).path("unallocatedAmount").decimalValue()).isEqualByComparingTo("1400");

        assertThat(api.patch(url, body("totalAmount", 600), f.admin()).statusCode()).isEqualTo(200); // exactly allocated
        var low = api.patch(url, body("totalAmount", "599.99"), f.admin());
        assertFailure(low, 409);
        assertThat(message(low)).contains("less than what is already allocated");
        assertFailure(api.patch(url, body(), f.admin()), 400);
        assertFailure(api.patch(url, body("totalAmount", -5), f.admin()), 400);
        assertFailure(api.patch(url, body("name", "  "), f.admin()), 400);
        assertThat(data(api.get(url, f.admin())).path("totalAmount").decimalValue()).isEqualByComparingTo("600");
    }

    @Test
    void archivedPlanCannotBeEditedOrAllocated() {
        Family f = family("archwrite");
        String id = data(create(f, f.admin(), "year", 2026, "month", 11, "totalAmount", 1000)).path("id").asText();
        api.putAllocation(f.admin(), f.gid(), id, GROCERIES, 100);
        api.post(plans(f.gid()) + "/" + id + "/archive", null, f.admin());
        String url = plans(f.gid()) + "/" + id;
        assertFailure(api.patch(url, body("name", "x"), f.admin()), 409);
        assertFailure(api.call("PUT", allocs(f.gid(), id) + "/" + TRANSPORT, body("amount", 10), f.admin().token()), 409);
        assertFailure(api.delete(allocs(f.gid(), id) + "/" + GROCERIES, f.admin()), 409);
        assertFailure(api.call("PUT", allocs(f.gid(), id), body("allocations", List.of()), f.admin().token()), 409);
        // reads still work and the allocation is intact
        assertThat(data(api.get(allocs(f.gid(), id), f.viewer())).path("allocations")).hasSize(1);
        assertThat(api.get(url + "/summary", f.viewer()).statusCode()).isEqualTo(200);
    }

    // ---- delete -------------------------------------------------------------------------------------------------------

    @Test
    void deleteRemovesThePlanWithItsAllocationsUnlessItHasTransactions() throws SQLException {
        Family f = family("del");
        String empty = data(create(f, f.admin(), "year", 2026, "month", 1, "totalAmount", 100)).path("id").asText();
        api.putAllocation(f.admin(), f.gid(), empty, GROCERIES, 50);
        var del = api.delete(plans(f.gid()) + "/" + empty, f.editor());
        assertThat(del.statusCode()).as(del.body()).isEqualTo(200);
        assertThat(api.get(plans(f.gid()) + "/" + empty, f.admin()).statusCode()).isEqualTo(404);
        assertThat(api.scalar("select count(*) from budget_allocations where plan_id = ?::uuid", empty)).isZero();
        assertThat(api.delete(plans(f.gid()) + "/" + empty, f.admin()).statusCode()).isEqualTo(404);

        String used = data(create(f, f.admin(), "year", 2026, "month", 2, "totalAmount", 100)).path("id").asText();
        api.insertTransaction(used, GROCERIES, f.admin().id(), "10", "INCOME", "2026-02-03");
        var refused = api.delete(plans(f.gid()) + "/" + used, f.admin());
        assertFailure(refused, 409);
        assertThat(message(refused)).contains("Archive it instead");
        assertThat(api.get(plans(f.gid()) + "/" + used, f.admin()).statusCode()).isEqualTo(200);
        // archiving is the way out and frees the month
        assertThat(api.post(plans(f.gid()) + "/" + used + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(create(f, f.admin(), "year", 2026, "month", 2).statusCode()).isEqualTo(201);
    }

    // ---- roles --------------------------------------------------------------------------------------------------------

    @Test
    void viewerCanReadButEveryWriteIs403AndEditorMayWrite() {
        Family f = family("roles");
        String id = data(create(f, f.editor(), "year", 2026, "month", 11, "totalAmount", 1000)).path("id").asText();
        api.putAllocation(f.editor(), f.gid(), id, GROCERIES, 100);
        String url = plans(f.gid()) + "/" + id;
        Person v = f.viewer();
        assertFailure(api.post(plans(f.gid()), body("year", 2026, "month", 12), v), 403);
        assertFailure(api.patch(url, body("name", "x"), v), 403);
        assertFailure(api.post(url + "/archive", null, v), 403);
        assertFailure(api.post(url + "/restore", null, v), 403);
        assertFailure(api.delete(url, v), 403);
        assertFailure(api.call("PUT", allocs(f.gid(), id) + "/" + TRANSPORT, body("amount", 10), v.token()), 403);
        assertFailure(api.patch(allocs(f.gid(), id) + "/" + GROCERIES, body("alertThresholdPct", 90), v), 403);
        assertFailure(api.delete(allocs(f.gid(), id) + "/" + GROCERIES, v), 403);
        assertFailure(api.call("PUT", allocs(f.gid(), id), body("allocations", List.of()), v.token()), 403);
        assertThat(api.get(plans(f.gid()), v).statusCode()).isEqualTo(200);
        assertThat(api.get(url, v).statusCode()).isEqualTo(200);
        assertThat(api.get(allocs(f.gid(), id), v).statusCode()).isEqualTo(200);
        assertThat(api.get(url + "/summary", v).statusCode()).isEqualTo(200);
        assertThat(api.get(plans(f.gid()) + "/current?month=2026-11", v).statusCode()).isEqualTo(200);
        // nothing changed
        assertThat(data(api.get(url, f.admin())).path("name").asText()).isEqualTo("November 2026 budget");
        assertThat(data(api.get(allocs(f.gid(), id), f.admin())).path("allocations")).hasSize(1);
    }

    @Test
    void unauthenticatedAndMalformedIdsAreRejected() {
        Family f = family("auth");
        assertThat(api.call("GET", plans(f.gid()), null, null).statusCode()).isEqualTo(401);
        assertThat(api.call("GET", plans(f.gid()) + "/current", null, null).statusCode()).isEqualTo(401);
        assertFailure(api.get(plans(f.gid()) + "/not-a-uuid", f.admin()), 400);
        assertFailure(api.get(plans(f.gid()) + "/not-a-uuid/summary", f.admin()), 400);
        assertFailure(api.get("/groups/not-a-uuid/plans", f.admin()), 400);
    }

    // ---- allocations --------------------------------------------------------------------------------------------------

    private static String newPlan(Family f, int month, Object total) {
        return api.createPlan(f.admin(), f.gid(), 2026, month, total).path("id").asText();
    }

    private static HttpResponse<String> put(Family f, Person who, String plan, String category, Object... kv) {
        return api.call("PUT", allocs(f.gid(), plan) + "/" + category, body(kv), who.token());
    }

    @Test
    void putCreatesThenUpdatesAnAllocationWith201Then200() {
        Family f = family("put");
        String plan = newPlan(f, 11, 1000);
        var created = put(f, f.editor(), plan, GROCERIES, "amount", "250.50", "alertThresholdPct", 90);
        assertThat(created.statusCode()).as(created.body()).isEqualTo(201);
        JsonNode a = data(created);
        assertThat(a.path("categoryId").asText()).isEqualTo(GROCERIES);
        assertThat(a.path("categoryName").asText()).isEqualTo("Groceries");
        assertThat(a.path("categoryIcon").asText()).isEqualTo("shopping_cart");
        assertThat(a.path("categoryColor").asText()).isEqualTo("#10B981");
        assertThat(a.path("amount").decimalValue()).isEqualByComparingTo("250.50");
        assertThat(a.path("alertThresholdPct").asInt()).isEqualTo(90);
        assertThat(a.path("planId").asText()).isEqualTo(plan);

        var updated = put(f, f.admin(), plan, GROCERIES, "amount", 300);
        assertThat(updated.statusCode()).isEqualTo(200);
        assertThat(data(updated).path("amount").decimalValue()).isEqualByComparingTo("300");
        assertThat(data(updated).path("alertThresholdPct").asInt()).isEqualTo(80); // null means default
        assertThat(data(updated).path("id").asText()).isEqualTo(a.path("id").asText());

        JsonNode list = data(api.get(allocs(f.gid(), plan), f.viewer()));
        assertThat(list.path("allocations")).hasSize(1);
        assertThat(list.path("totalAmount").decimalValue()).isEqualByComparingTo("1000");
        assertThat(list.path("allocatedAmount").decimalValue()).isEqualByComparingTo("300");
        assertThat(list.path("unallocatedAmount").decimalValue()).isEqualByComparingTo("700");
    }

    @Test
    void amountAndThresholdValidation() {
        Family f = family("amt");
        String plan = newPlan(f, 11, "100000000");
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 0), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", -10), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", "10.001"), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", "10000000.01"), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", "abc"), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 100, "alertThresholdPct", 70), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 100, "alertThresholdPct", 100), 400);
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 100, "alertThresholdPct", 0), 400);
        assertThat(message(put(f, f.admin(), plan, GROCERIES, "amount", 100, "alertThresholdPct", 85))).contains("75, 80 or 90");
        for (int pct : new int[] {75, 80, 90}) {
            assertThat(put(f, f.admin(), plan, GROCERIES, "amount", 100, "alertThresholdPct", pct).statusCode()).isIn(200, 201);
        }
        assertThat(put(f, f.admin(), plan, TRANSPORT, "amount", "10000000.00").statusCode()).isEqualTo(201);
        assertThat(put(f, f.admin(), plan, DINING, "amount", "0.01").statusCode()).isEqualTo(201);
        assertThat(put(f, f.admin(), plan, DINING, "amount", "5.5").statusCode()).isEqualTo(200);
    }

    @Test
    void allocationsCannotExceedTheTotalAndUnallocatedIsTotalMinusSum() {
        Family f = family("total");
        String plan = newPlan(f, 11, 1000);
        assertThat(put(f, f.admin(), plan, GROCERIES, "amount", 600).statusCode()).isEqualTo(201);
        var over = put(f, f.admin(), plan, TRANSPORT, "amount", "400.01");
        assertFailure(over, 409);
        assertThat(message(over)).contains("more than the plan total");
        assertThat(put(f, f.admin(), plan, TRANSPORT, "amount", 400).statusCode()).isEqualTo(201); // exactly the total
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 601), 409); // raising one beyond the total
        assertThat(put(f, f.admin(), plan, GROCERIES, "amount", 500).statusCode()).isEqualTo(200); // lowering is fine
        JsonNode list = data(api.get(allocs(f.gid(), plan), f.admin()));
        assertThat(list.path("unallocatedAmount").decimalValue()).isEqualByComparingTo("100");
        // a plan with total 0 accepts no allocation
        String zero = newPlan(f, 12, null);
        assertFailure(put(f, f.admin(), zero, GROCERIES, "amount", 1), 409);
    }

    @Test
    void categoryMustBeAnExpenseCategoryVisibleToTheGroup() {
        Family f = family("cat");
        Family other = family("cat-other");
        String plan = newPlan(f, 11, 100000);
        assertFailure(put(f, f.admin(), plan, SALARY, "amount", 10), 400); // income
        assertFailure(put(f, f.admin(), plan, java.util.UUID.randomUUID().toString(), "amount", 10), 404);
        String foreign = api.createCategory(other.admin(), other.gid(), "Foreign", "EXPENSE", null).path("id").asText();
        assertFailure(put(f, f.admin(), plan, foreign, "amount", 10), 404); // other group's custom category
        String own = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        assertThat(put(f, f.admin(), plan, own, "amount", 10).statusCode()).isEqualTo(201);
        assertThat(data(api.get(allocs(f.gid(), plan), f.admin())).path("allocations").get(0).path("categoryName").asText())
                .isEqualTo("Pets");
    }

    @Test
    void archivedAndHiddenCategoriesCannotGetNewAllocationsButExistingOnesMayStay() {
        Family f = family("hide");
        String plan = newPlan(f, 11, 100000);
        String pets = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String fish = api.createCategory(f.admin(), f.gid(), "Fish", "EXPENSE", null).path("id").asText();
        // allocate Dining (system) and Pets, then hide Dining and archive Pets
        assertThat(put(f, f.admin(), plan, DINING, "amount", 100).statusCode()).isEqualTo(201);
        assertThat(put(f, f.admin(), plan, pets, "amount", 100).statusCode()).isEqualTo(201);
        assertThat(api.post("/groups/" + f.gid() + "/categories/" + DINING + "/hide", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.post("/groups/" + f.gid() + "/categories/" + pets + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        // existing allocations can still be edited, also through the bulk replace
        assertThat(put(f, f.admin(), plan, DINING, "amount", 150).statusCode()).isEqualTo(200);
        assertThat(put(f, f.admin(), plan, pets, "amount", 160).statusCode()).isEqualTo(200);
        var keep = api.call("PUT", allocs(f.gid(), plan), body("allocations", List.of(
                body("categoryId", DINING, "amount", 100), body("categoryId", pets, "amount", 100))), f.admin().token());
        assertThat(keep.statusCode()).as(keep.body()).isEqualTo(200);
        // new allocations on hidden/archived categories are refused
        assertFailure(put(f, f.admin(), plan, GROCERIES + "x", "amount", 1), 400);
        api.post("/groups/" + f.gid() + "/categories/" + GROCERIES + "/hide", null, f.admin());
        assertThat(message(put(f, f.admin(), plan, GROCERIES, "amount", 10))).contains("hidden");
        assertFailure(put(f, f.admin(), plan, GROCERIES, "amount", 10), 409);
        // a hidden parent hides its children for new allocations too
        assertFailure(put(f, f.admin(), plan, MILK, "amount", 10), 409);
        api.post("/groups/" + f.gid() + "/categories/" + fish + "/archive", null, f.admin());
        var archived = put(f, f.admin(), plan, fish, "amount", 10);
        assertFailure(archived, 409);
        assertThat(message(archived)).contains("archived");
    }

    @Test
    void parentAndChildCannotBothBeAllocatedInOnePlan() {
        Family f = family("tree");
        String plan = newPlan(f, 11, 100000);
        assertThat(put(f, f.admin(), plan, GROCERIES, "amount", 500).statusCode()).isEqualTo(201);
        var child = put(f, f.admin(), plan, MILK, "amount", 100);
        assertFailure(child, 409);
        assertThat(message(child)).contains("Groceries").contains("Milk & dairy").contains("cannot both");
        // the other direction
        assertThat(put(f, f.admin(), plan, FUEL, "amount", 100).statusCode()).isEqualTo(201);
        assertFailure(put(f, f.admin(), plan, TRANSPORT, "amount", 100), 409);
        // two different children of one parent are fine
        assertThat(put(f, f.admin(), plan, systemId("expense.dining.restaurants"), "amount", 10).statusCode()).isEqualTo(201);
        assertThat(put(f, f.admin(), plan, systemId("expense.dining.cafes_chai"), "amount", 10).statusCode()).isEqualTo(201);
        assertThat(data(api.get(allocs(f.gid(), plan), f.admin())).path("allocations")).hasSize(4);
    }

    @Test
    void patchThresholdAndDelete() {
        Family f = family("thr");
        String plan = newPlan(f, 11, 1000);
        put(f, f.admin(), plan, GROCERIES, "amount", 100);
        String url = allocs(f.gid(), plan) + "/" + GROCERIES;
        var r = api.patch(url, body("alertThresholdPct", 75), f.editor());
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        assertThat(data(r).path("alertThresholdPct").asInt()).isEqualTo(75);
        assertThat(data(r).path("amount").decimalValue()).isEqualByComparingTo("100");
        assertFailure(api.patch(url, body("alertThresholdPct", 60), f.editor()), 400);
        assertFailure(api.patch(url, body(), f.editor()), 400);
        assertFailure(api.patch(allocs(f.gid(), plan) + "/" + TRANSPORT, body("alertThresholdPct", 90), f.editor()), 404);

        assertThat(api.delete(url, f.editor()).statusCode()).isEqualTo(200);
        assertFailure(api.delete(url, f.editor()), 404);
        assertThat(data(api.get(allocs(f.gid(), plan), f.admin())).path("allocations")).isEmpty();
    }

    @Test
    void bulkReplaceIsAtomicAndValidatesTotalDuplicatesAndTree() {
        Family f = family("bulk");
        String plan = newPlan(f, 11, 1000);
        put(f, f.admin(), plan, GROCERIES, "amount", 100);
        put(f, f.admin(), plan, TRANSPORT, "amount", 100);
        String url = allocs(f.gid(), plan);

        var ok = api.call("PUT", url, body("allocations", List.of(
                body("categoryId", GROCERIES, "amount", 400, "alertThresholdPct", 90),
                body("categoryId", DINING, "amount", "250.25"))), f.editor().token());
        assertThat(ok.statusCode()).as(ok.body()).isEqualTo(200);
        JsonNode d = data(ok);
        assertThat(d.path("allocations")).hasSize(2); // Transport removed
        assertThat(d.path("allocatedAmount").decimalValue()).isEqualByComparingTo("650.25");
        assertThat(d.path("unallocatedAmount").decimalValue()).isEqualByComparingTo("349.75");

        // each failure leaves the previous set untouched
        List<Object[]> bad = List.of(
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 900), body("categoryId", DINING, "amount", 200)), 409},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 10), body("categoryId", GROCERIES, "amount", 20)), 400},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 10), body("categoryId", MILK, "amount", 20)), 409},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 10), body("categoryId", SALARY, "amount", 20)), 400},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 10), body("categoryId", java.util.UUID.randomUUID().toString(), "amount", 20)), 404},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 0)), 400},
                new Object[] {List.of(body("categoryId", GROCERIES, "amount", 10, "alertThresholdPct", 50)), 400},
                new Object[] {List.of(body("amount", 10)), 400});
        for (Object[] b : bad) {
            @SuppressWarnings("unchecked")
            var r = api.call("PUT", url, body("allocations", b[0]), f.admin().token());
            assertThat(r.statusCode()).as(r.body()).isEqualTo((Integer) b[1]);
            JsonNode now = data(api.get(url, f.admin()));
            assertThat(now.path("allocations")).hasSize(2);
            assertThat(now.path("allocatedAmount").decimalValue()).isEqualByComparingTo("650.25");
        }
        assertFailure(api.call("PUT", url, body(), f.admin().token()), 400); // allocations missing
        assertFailure(api.call("PUT", url, body("allocations", null), f.admin().token()), 400);

        // the total can be raised in the same call; the new total is what is checked
        var raise = api.call("PUT", url, body("totalAmount", 3000, "allocations", List.of(
                body("categoryId", GROCERIES, "amount", 2000), body("categoryId", DINING, "amount", 1000))), f.admin().token());
        assertThat(raise.statusCode()).as(raise.body()).isEqualTo(200);
        assertThat(data(raise).path("totalAmount").decimalValue()).isEqualByComparingTo("3000");
        // a failing call must not change the total either
        var failRaise = api.call("PUT", url, body("totalAmount", 5000, "allocations", List.of(
                body("categoryId", GROCERIES, "amount", 9000))), f.admin().token());
        assertFailure(failRaise, 409);
        assertThat(data(api.get(plans(f.gid()) + "/" + plan, f.admin())).path("totalAmount").decimalValue())
                .isEqualByComparingTo("3000");

        // empty list clears everything
        var clear = api.call("PUT", url, body("allocations", List.of()), f.admin().token());
        assertThat(clear.statusCode()).isEqualTo(200);
        assertThat(data(clear).path("allocations")).isEmpty();
    }

    @Test
    void allocationRowsStoreThePlanPeriod() throws SQLException {
        Family f = family("period");
        String plan = newPlan(f, 2, 1000);
        put(f, f.admin(), plan, GROCERIES, "amount", 100);
        assertThat(api.text("select period_start::text || '/' || period_end::text from budget_allocations where plan_id = ?::uuid", plan))
                .isEqualTo("2026-02-01/2026-02-28");
    }

    // ---- copy previous month ------------------------------------------------------------------------------------------

    @Test
    void copyFromPreviousTakesTotalAndAllocationsAndSkipsArchivedOrHiddenCategories() {
        Family f = family("copy");
        String oct = newPlan(f, 10, 5000);
        String pets = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        put(f, f.admin(), oct, GROCERIES, "amount", 2000, "alertThresholdPct", 90);
        put(f, f.admin(), oct, TRANSPORT, "amount", 1000);
        put(f, f.admin(), oct, pets, "amount", 500);
        api.post("/groups/" + f.gid() + "/categories/" + pets + "/archive", null, f.admin());

        var r = create(f, f.editor(), "year", 2026, "month", 11, "copyFromPrevious", true);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        JsonNode p = data(r);
        assertThat(p.path("totalAmount").decimalValue()).isEqualByComparingTo("5000");
        assertThat(p.path("copiedAllocations").asInt()).isEqualTo(2);
        assertThat(p.path("skippedAllocations").asInt()).isEqualTo(1);
        assertThat(p.path("allocationCount").asInt()).isEqualTo(2);
        assertThat(p.path("allocatedAmount").decimalValue()).isEqualByComparingTo("3000");
        JsonNode list = data(api.get(allocs(f.gid(), p.path("id").asText()), f.admin())).path("allocations");
        assertThat(list).hasSize(2);
        assertThat(list.get(0).path("categoryId").asText()).isEqualTo(GROCERIES);
        assertThat(list.get(0).path("alertThresholdPct").asInt()).isEqualTo(90);
        // the source plan is untouched
        assertThat(data(api.get(allocs(f.gid(), oct), f.admin())).path("allocations")).hasSize(3);
    }

    @Test
    void copyFromPreviousWithExplicitTotalAndFailureCases() {
        Family f = family("copy2");
        // no previous plan
        var none = create(f, f.admin(), "year", 2026, "month", 11, "copyFromPrevious", true);
        assertFailure(none, 404);
        assertThat(message(none)).contains("previous month");
        String oct = newPlan(f, 10, 5000);
        put(f, f.admin(), oct, GROCERIES, "amount", 2000);
        // an explicit total smaller than the copied allocations is refused and nothing is created
        assertFailure(create(f, f.admin(), "year", 2026, "month", 11, "copyFromPrevious", true, "totalAmount", 1999), 409);
        assertThat(data(api.get(plans(f.gid()) + "?month=2026-11", f.admin()))).isEmpty();
        // an explicit total wins otherwise
        JsonNode p = data(create(f, f.admin(), "year", 2026, "month", 11, "copyFromPrevious", true, "totalAmount", 7000));
        assertThat(p.path("totalAmount").decimalValue()).isEqualByComparingTo("7000");
        assertThat(p.path("copiedAllocations").asInt()).isEqualTo(1);
        // an archived previous month does not count as a source
        api.post(plans(f.gid()) + "/" + p.path("id").asText() + "/archive", null, f.admin());
        assertFailure(create(f, f.admin(), "year", 2026, "month", 12, "copyFromPrevious", true), 404);
        // copyFromPrevious=false behaves like a normal create; january copies from december of the year before
        assertThat(create(f, f.admin(), "year", 2026, "month", 12, "copyFromPrevious", false).statusCode()).isEqualTo(201);
        Family g = family("copy3");
        String dec = api.createPlan(g.admin(), g.gid(), 2026, 12, 900).path("id").asText();
        put(g, g.admin(), dec, GROCERIES, "amount", 100);
        JsonNode jan = data(create(g, g.admin(), "year", 2027, "month", 1, "copyFromPrevious", true));
        assertThat(jan.path("copiedAllocations").asInt()).isEqualTo(1);
        assertThat(jan.path("startDate").asText()).isEqualTo("2027-01-01");
    }

    @Test
    void personalGroupPlansWorkLikeAnyOther() {
        Person a = api.newPerson("personal");
        String gid = api.personalGroupId(a);
        JsonNode p = api.createPlan(a, gid, 2026, 11, 1000);
        assertThat(api.putAllocation(a, gid, p.path("id").asText(), GROCERIES, 100).path("amount").decimalValue())
                .isEqualByComparingTo("100");
    }
}
