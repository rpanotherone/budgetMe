package com.spenticals.transactions;

import static com.spenticals.transactions.TransactionsApi.cats;
import static com.spenticals.transactions.TransactionsApi.systemId;
import static com.spenticals.transactions.TransactionsApi.txnBody;
import static com.spenticals.transactions.TransactionsApi.txns;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.transactions.TransactionsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Transactions end to end: real app, real Postgres (scratch DB), every endpoint and rule of module 5. */
class TransactionsApiE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final String MILK = systemId("expense.groceries.milk_dairy");
    private static final String DAIRY_PARENT = GROCERIES;
    private static final String TRANSPORT = systemId("expense.transport");
    private static final String FUEL = systemId("expense.transport.fuel");
    private static final String DINING = systemId("expense.dining");
    private static final String SALARY = systemId("income.salary");
    private static final String BUSINESS = systemId("income.business");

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
        JsonNode b = TransactionsApi.json(r);
        assertThat(b.path("success").asBoolean(true)).isFalse();
        assertThat(b.path("message").asText()).isNotBlank();
        assertThat(b.path("data").isNull()).isTrue();
    }

    private static String message(HttpResponse<String> r) {
        return TransactionsApi.json(r).path("message").asText();
    }

    private static JsonNode data(HttpResponse<String> r) {
        return TransactionsApi.data(r);
    }

    private static HttpResponse<String> post(Family f, Person who, Object body) {
        return api.post(txns(f.gid()), body, who);
    }

    private static HttpResponse<String> patch(Family f, Person who, String id, Object body) {
        return api.patch(txns(f.gid()) + "/" + id, body, who);
    }

    private static JsonNode list(Family f, Person who, String query) {
        var r = api.get(txns(f.gid()) + (query.isEmpty() ? "" : "?" + query), who);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        return data(r);
    }

    private static List<String> ids(JsonNode page) {
        List<String> out = new ArrayList<>();
        page.path("items").forEach(i -> out.add(i.path("id").asText()));
        return out;
    }

    private static List<String> descriptions(JsonNode page) {
        List<String> out = new ArrayList<>();
        page.path("items").forEach(i -> out.add(i.path("description").asText()));
        return out;
    }

    // ---- create ---------------------------------------------------------------------------------------------------

    @Test
    void createsAnExpenseWithServerSetFieldsAndNeverExposesTheEmail() {
        Family f = family("create");
        var r = post(f, f.editor(), txnBody("EXPENSE", "250.5", GROCERIES, "2026-11-10", "  Weekly  vegetables  "));
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        assertThat(message(r)).isEqualTo("Transaction created");
        JsonNode t = data(r);
        assertThat(t.path("type").asText()).isEqualTo("EXPENSE");
        assertThat(t.path("amount").decimalValue()).isEqualByComparingTo("250.50");
        assertThat(t.path("txnDate").asText()).isEqualTo("2026-11-10");
        assertThat(t.path("description").asText()).isEqualTo("Weekly  vegetables");
        assertThat(t.path("groupId").asText()).isEqualTo(f.gid());
        assertThat(t.path("categoryId").asText()).isEqualTo(GROCERIES);
        assertThat(t.path("categoryName").asText()).isEqualTo("Groceries");
        assertThat(t.path("parentCategoryId").isNull()).isTrue();
        assertThat(t.path("createdBy").path("id").asText()).isEqualTo(f.editor().id().toString());
        assertThat(t.path("createdBy").path("name").asText()).isEqualTo("Person " + "create-e");
        assertThat(t.path("createdBy").size()).isEqualTo(2);
        assertThat(t.path("version").asLong()).isZero();
        assertThat(t.path("canModify").asBoolean()).isTrue();
        assertThat(t.path("createdAt").asText()).isNotBlank();
        assertThat(t.path("planId").isNull()).isTrue();
        assertThat(t.path("receiptUrl").isNull()).isTrue();
        assertThat(t.path("recurring").asBoolean(true)).isFalse();
        assertThat(t.path("recurrenceRule").isNull()).isTrue();
        assertThat(r.body()).doesNotContain("@example.com");

        var got = api.get(txns(f.gid()) + "/" + t.path("id").asText(), f.viewer());
        assertThat(got.statusCode()).isEqualTo(200);
        assertThat(data(got).path("canModify").asBoolean(true)).isFalse(); // a viewer can read but not change
        assertThat(data(got).path("createdBy").path("name").asText()).isEqualTo("Person create-e");
    }

    @Test
    void createsIncomeInTheSameTableWithoutAPlanLinkEvenWhenAPlanExists() throws SQLException {
        Family f = family("income");
        api.createPlan(f.admin(), f.gid(), 2026, 11, 1000);
        JsonNode t = api.income(f.admin(), f.gid(), 50000, SALARY, "2026-11-01", "November salary");
        assertThat(t.path("type").asText()).isEqualTo("INCOME");
        assertThat(t.path("planId").isNull()).isTrue();
        assertThat(api.text("select type::text from transactions where id = ?::uuid", t.path("id").asText())).isEqualTo("INCOME");
        assertThat(api.text("select group_id::text from transactions where id = ?::uuid", t.path("id").asText())).isEqualTo(f.gid());
    }

    @Test
    void reservedFieldsAndAClientPlanIdAreIgnoredWithoutValidation() throws SQLException {
        Family f = family("reserved");
        Map<String, Object> b = txnBody("EXPENSE", 10, GROCERIES, "2026-11-10", null);
        b.put("planId", "not-a-uuid");
        b.put("receiptUrl", 12345);
        b.put("isRecurring", "maybe");
        b.put("recurring", true);
        b.put("recurrenceRule", List.of("x"));
        b.put("syncDeviceId", "x".repeat(500));
        b.put("syncVersion", "abc");
        b.put("groupId", "00000000-0000-0000-0000-000000000000");
        b.put("userId", "00000000-0000-0000-0000-000000000000");
        var r = post(f, f.admin(), b);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        String id = data(r).path("id").asText();
        assertThat(data(r).path("recurring").asBoolean(true)).isFalse();
        assertThat(api.text("select coalesce(receipt_url,'-') || is_recurring::text || coalesce(recurrence_rule,'-') || coalesce(sync_device_id,'-') || coalesce(sync_version::text,'-') || coalesce(plan_id::text,'-') from transactions where id = ?::uuid", id))
                .isEqualTo("-false----");
        assertThat(api.text("select user_id::text from transactions where id = ?::uuid", id)).isEqualTo(f.admin().id().toString());

        var p = patch(f, f.admin(), id, body("version", 0, "amount", 11, "receiptUrl", "x", "isRecurring", true, "planId", "zzz"));
        assertThat(p.statusCode()).as(p.body()).isEqualTo(200);
        assertThat(api.text("select coalesce(receipt_url,'-') || is_recurring::text from transactions where id = ?::uuid", id)).isEqualTo("-false");
    }

    @Test
    void amountRules() {
        Family f = family("amount");
        for (Object bad : new Object[] {0, -1, "-0.01", "0.00", "1.234", "100000000.01", "100000001", "1e9"}) {
            var r = post(f, f.admin(), txnBody("EXPENSE", bad, GROCERIES, "2026-11-10", null));
            assertFailure(r, 400);
        }
        assertThat(message(post(f, f.admin(), txnBody("EXPENSE", 0, GROCERIES, "2026-11-10", null)))).isEqualTo("amount must be more than 0");
        assertThat(message(post(f, f.admin(), txnBody("EXPENSE", "1.234", GROCERIES, "2026-11-10", null)))).isEqualTo("amount can have at most 2 decimal places");
        for (Object ok : new Object[] {"0.01", 1, "99.90", "100000000", "100000000.00", "1.50", "2.500"}) {
            var r = post(f, f.admin(), txnBody("EXPENSE", ok, GROCERIES, "2026-11-10", null));
            assertThat(r.statusCode()).as("%s %s", ok, r.body()).isEqualTo(201);
        }
        var big = post(f, f.admin(), txnBody("INCOME", "100000000.00", SALARY, "2026-11-10", null));
        assertThat(data(big).path("amount").decimalValue()).isEqualByComparingTo("100000000");
        assertFailure(post(f, f.admin(), body("type", "EXPENSE", "categoryId", GROCERIES, "txnDate", "2026-11-10")), 400); // no amount
        assertFailure(post(f, f.admin(), "{\"type\":\"EXPENSE\",\"amount\":\"abc\",\"categoryId\":\"" + GROCERIES + "\",\"txnDate\":\"2026-11-10\"}"), 400);
    }

    @Test
    void typeDateAndRequiredFieldRules() {
        Family f = family("dates");
        assertFailure(post(f, f.admin(), txnBody("TRANSFER", 5, GROCERIES, "2026-11-10", null)), 400);
        assertFailure(post(f, f.admin(), txnBody("", 5, GROCERIES, "2026-11-10", null)), 400);
        assertFailure(post(f, f.admin(), body("amount", 5, "categoryId", GROCERIES, "txnDate", "2026-11-10")), 400); // no type
        assertFailure(post(f, f.admin(), body("type", "EXPENSE", "amount", 5, "txnDate", "2026-11-10")), 400);       // no category
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "10/11/2026", null)), 400);
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-02-30", null)), 400);
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, "not-a-uuid", "2026-11-10", null)), 400);
        assertFailure(post(f, f.admin(), "{not json"), 400);
        assertThat(post(f, f.admin(), txnBody("expense", 5, GROCERIES, "2026-11-10", null)).statusCode()).isEqualTo(201); // any case

        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2000-01-01", null)).statusCode()).isEqualTo(201);
        var early = post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "1999-12-31", null));
        assertFailure(early, 400);
        assertThat(message(early)).isEqualTo("txnDate must not be before 2000-01-01");
        LocalDate limit = LocalDate.now().plusYears(1);
        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, limit.toString(), null)).statusCode()).isEqualTo(201);
        var late = post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, limit.plusDays(1).toString(), null));
        assertFailure(late, 400);
        assertThat(message(late)).isEqualTo("txnDate must not be more than 1 year in the future");
    }

    @Test
    void missingTxnDateDefaultsToTodayAndAnExplicitDateStillWins() {
        Family f = family("datedef");
        var omitted = post(f, f.admin(), body("type", "EXPENSE", "amount", 5, "categoryId", GROCERIES));
        assertThat(omitted.statusCode()).as(omitted.body()).isEqualTo(201);
        assertThat(data(omitted).path("txnDate").asText()).isEqualTo(LocalDate.now().toString());
        var nulled = post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, null, null));
        assertThat(nulled.statusCode()).as(nulled.body()).isEqualTo(201);
        assertThat(data(nulled).path("txnDate").asText()).isEqualTo(LocalDate.now().toString());
        var explicit = post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-03-04", null));
        assertThat(data(explicit).path("txnDate").asText()).isEqualTo("2026-03-04");
    }

    @Test
    void descriptionRules() {
        Family f = family("desc");
        assertThat(data(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", null))).path("description").isNull()).isTrue();
        assertThat(data(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "   "))).path("description").isNull()).isTrue();
        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "a".repeat(500))).statusCode()).isEqualTo(201);
        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "सब्जी ".repeat(50).strip())).statusCode()).isEqualTo(201);
        var longer = post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "a".repeat(501)));
        assertFailure(longer, 400);
        assertThat(message(longer)).isEqualTo("description must be at most 500 characters");
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "line1\nline2")), 400);
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "nul\u0000byte")), 400);
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "tab\there")), 400);
    }

    @Test
    void categoryRules() {
        Family f = family("cat");
        Family other = family("cat-other");
        // type must match
        var wrong1 = post(f, f.admin(), txnBody("EXPENSE", 5, SALARY, "2026-11-10", null));
        assertFailure(wrong1, 400);
        assertThat(message(wrong1)).isEqualTo("An expense needs an EXPENSE category");
        var wrong2 = post(f, f.admin(), txnBody("INCOME", 5, GROCERIES, "2026-11-10", null));
        assertFailure(wrong2, 400);
        assertThat(message(wrong2)).isEqualTo("An income needs an INCOME category");
        // unknown and foreign custom categories are 404
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, "00000000-0000-0000-0000-0000000000ff", "2026-11-10", null)), 404);
        String foreign = api.createCategory(other.admin(), other.gid(), "Foreign custom", "EXPENSE", null).path("id").asText();
        var r404 = post(f, f.admin(), txnBody("EXPENSE", 5, foreign, "2026-11-10", null));
        assertFailure(r404, 404);
        assertThat(message(r404)).isEqualTo("Category not found");
        // own custom category, child categories, system categories work
        String custom = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, custom, "2026-11-10", null)).statusCode()).isEqualTo(201);
        var child = post(f, f.admin(), txnBody("EXPENSE", 5, MILK, "2026-11-10", null));
        assertThat(child.statusCode()).isEqualTo(201);
        assertThat(data(child).path("parentCategoryId").asText()).isEqualTo(GROCERIES);
        assertThat(data(child).path("categoryName").asText()).isEqualTo("Milk & dairy");
        // archived (custom) is 409 for new data
        api.post(cats(f.gid()) + "/" + custom + "/archive", null, f.admin());
        var archived = post(f, f.admin(), txnBody("EXPENSE", 5, custom, "2026-11-10", null));
        assertFailure(archived, 409);
        assertThat(message(archived)).isEqualTo("This category is archived and cannot be used for a transaction");
        // hidden: own flag and parent's flag
        api.post(cats(f.gid()) + "/" + DINING + "/hide", null, f.admin());
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, DINING, "2026-11-10", null)), 409);
        api.post(cats(f.gid()) + "/" + TRANSPORT + "/hide", null, f.admin());
        assertFailure(post(f, f.admin(), txnBody("EXPENSE", 5, FUEL, "2026-11-10", null)), 409); // parent hidden
        // hiding is per group: the other group still uses them
        assertThat(post(other, other.admin(), txnBody("EXPENSE", 5, DINING, "2026-11-10", null)).statusCode()).isEqualTo(201);
        api.post(cats(f.gid()) + "/" + DINING + "/unhide", null, f.admin());
        assertThat(post(f, f.admin(), txnBody("EXPENSE", 5, DINING, "2026-11-10", null)).statusCode()).isEqualTo(201);
    }

    @Test
    void effectiveCategoryNameFollowsTheGroupsOverrideAndOldRowsKeepResolving() {
        Family f = family("override");
        JsonNode t = api.expense(f.admin(), f.gid(), 5, GROCERIES, "2026-11-10", null);
        api.patch(cats(f.gid()) + "/" + GROCERIES, body("displayName", "Kirana"), f.admin());
        var got = api.get(txns(f.gid()) + "/" + t.path("id").asText(), f.admin());
        assertThat(data(got).path("categoryName").asText()).isEqualTo("Kirana");
        // an archived custom category keeps resolving on old rows and can stay on an edit of the same row
        String custom = api.createCategory(f.admin(), f.gid(), "Hobby", "EXPENSE", null).path("id").asText();
        JsonNode h = api.expense(f.admin(), f.gid(), 5, custom, "2026-11-10", null);
        api.post(cats(f.gid()) + "/" + custom + "/archive", null, f.admin());
        var edit = patch(f, f.admin(), h.path("id").asText(), body("version", 0, "amount", 7, "categoryId", custom));
        assertThat(edit.statusCode()).as(edit.body()).isEqualTo(200);
        assertThat(data(edit).path("categoryName").asText()).isEqualTo("Hobby");
        // ... but moving a row INTO the archived category is refused
        assertFailure(patch(f, f.admin(), t.path("id").asText(), body("version", 0, "categoryId", custom)), 409);
    }

    // ---- plan link --------------------------------------------------------------------------------------------------

    @Test
    void expenseIsLinkedToTheActivePlanOfItsMonthAndFollowsTheDateOnEdit() {
        Family f = family("link");
        String nov = api.createPlan(f.admin(), f.gid(), 2026, 11, 1000).path("id").asText();
        String dec = api.createPlan(f.admin(), f.gid(), 2026, 12, 1000).path("id").asText();
        JsonNode a = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-11-30", null);
        JsonNode b = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-12-01", null);
        JsonNode c = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2027-01-15", null); // no plan for January
        assertThat(a.path("planId").asText()).isEqualTo(nov);
        assertThat(b.path("planId").asText()).isEqualTo(dec);
        assertThat(c.path("planId").isNull()).isTrue();

        // moving the date moves the link; an amount-only edit keeps it
        var moved = patch(f, f.admin(), a.path("id").asText(), body("version", 0, "txnDate", "2026-12-05"));
        assertThat(data(moved).path("planId").asText()).isEqualTo(dec);
        var amountOnly = patch(f, f.admin(), a.path("id").asText(), body("version", 1, "amount", 11));
        assertThat(data(amountOnly).path("planId").asText()).isEqualTo(dec);
        var toNoPlan = patch(f, f.admin(), a.path("id").asText(), body("version", 2, "txnDate", "2027-01-02"));
        assertThat(data(toNoPlan).path("planId").isNull()).isTrue();

        // an archived plan is not linked any more; a plan created later does not link old rows
        api.post("/groups/" + f.gid() + "/plans/" + nov + "/archive", null, f.admin());
        JsonNode d = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-11-20", null);
        assertThat(d.path("planId").isNull()).isTrue();
        api.createPlan(f.admin(), f.gid(), 2027, 1, 500);
        var again = api.get(txns(f.gid()) + "/" + c.path("id").asText(), f.admin());
        assertThat(data(again).path("planId").isNull()).isTrue();
    }

    // ---- get / list ---------------------------------------------------------------------------------------------------

    @Test
    void listFiltersEachOnItsOwnAndCombined() {
        Family f = family("filters");
        String custom = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        api.expense(f.admin(), f.gid(), "100.00", GROCERIES, "2026-11-01", "Rice and dal");       // 1
        api.expense(f.editor(), f.gid(), "200.00", MILK, "2026-11-05", "Milk packets");           // 2 (child of Groceries)
        api.expense(f.admin(), f.gid(), "300.00", FUEL, "2026-11-10", "Petrol 50% full tank");    // 3
        api.expense(f.editor(), f.gid(), "400.00", custom, "2026-11-10", "Dog_food");             // 4
        api.income(f.admin(), f.gid(), "5000.00", SALARY, "2026-11-30", "Salary");                // 5
        api.income(f.editor(), f.gid(), "700.00", BUSINESS, "2026-12-01", "Side gig");            // 6

        assertThat(list(f, f.viewer(), "").path("totalCount").asInt()).isEqualTo(6);
        assertThat(descriptions(list(f, f.viewer(), "type=INCOME"))).containsExactly("Side gig", "Salary");
        assertThat(descriptions(list(f, f.viewer(), "type=expense"))).hasSize(4);
        // category: a parent includes its children, a child only itself
        assertThat(descriptions(list(f, f.admin(), "categoryId=" + GROCERIES))).containsExactly("Milk packets", "Rice and dal");
        assertThat(descriptions(list(f, f.admin(), "categoryId=" + MILK))).containsExactly("Milk packets");
        assertThat(descriptions(list(f, f.admin(), "categoryId=" + custom))).containsExactly("Dog_food");
        // dates inclusive on both ends
        assertThat(descriptions(list(f, f.admin(), "from=2026-11-05&to=2026-11-10"))).hasSize(3);
        assertThat(descriptions(list(f, f.admin(), "from=2026-11-10&to=2026-11-10"))).hasSize(2);
        assertThat(descriptions(list(f, f.admin(), "from=2026-12-01"))).containsExactly("Side gig");
        assertThat(descriptions(list(f, f.admin(), "to=2026-11-01"))).containsExactly("Rice and dal");
        assertThat(list(f, f.admin(), "from=2026-11-02&to=2026-11-04").path("totalCount").asInt()).isZero();
        // text search: case-insensitive, substring, wildcards are literals
        assertThat(descriptions(list(f, f.admin(), "q=MILK"))).containsExactly("Milk packets");
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("50%")))).containsExactly("Petrol 50% full tank");
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("%")))).containsExactly("Petrol 50% full tank");
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("_")))).containsExactly("Dog_food");
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("g_f")))).containsExactly("Dog_food");
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("dog food")))).isEmpty();
        assertThat(descriptions(list(f, f.admin(), "q=" + enc("!")))).isEmpty();
        assertThat(list(f, f.admin(), "q=" + enc("   ")).path("totalCount").asInt()).isEqualTo(6); // blank = no filter
        // amounts inclusive
        assertThat(descriptions(list(f, f.admin(), "minAmount=300&maxAmount=400"))).containsExactlyInAnyOrder("Dog_food", "Petrol 50% full tank");
        assertThat(descriptions(list(f, f.admin(), "minAmount=5000"))).containsExactly("Salary");
        assertThat(descriptions(list(f, f.admin(), "maxAmount=100"))).containsExactly("Rice and dal");
        // creator
        assertThat(list(f, f.admin(), "createdBy=" + f.editor().id()).path("totalCount").asInt()).isEqualTo(3);
        assertThat(list(f, f.admin(), "createdBy=" + f.viewer().id()).path("totalCount").asInt()).isZero();
        // combined
        assertThat(descriptions(list(f, f.admin(), "type=EXPENSE&createdBy=" + f.editor().id() + "&from=2026-11-06&minAmount=1")))
                .containsExactly("Dog_food");
    }

    private static String enc(String s) {
        return java.net.URLEncoder.encode(s, java.nio.charset.StandardCharsets.UTF_8);
    }

    @Test
    void listParameterValidation() {
        Family f = family("params");
        for (String bad : new String[] {"type=TRANSFER", "from=2026-12-01&to=2026-11-01", "minAmount=5&maxAmount=1",
                "minAmount=-1", "page=-1", "size=0", "size=101", "page=100001", "from=yesterday", "categoryId=abc",
                "createdBy=abc", "minAmount=abc", "size=abc", "q=" + enc("a\nb"), "q=" + enc("x".repeat(101))}) {
            var r = api.get(txns(f.gid()) + "?" + bad, f.admin());
            assertFailure(r, 400);
        }
        assertFailure(api.get(txns(f.gid()) + "?categoryId=00000000-0000-0000-0000-0000000000ff", f.admin()), 404);
        assertThat(api.get(txns(f.gid()) + "?size=100&page=0", f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.get(txns(f.gid()) + "?size=1&page=100000", f.admin()).statusCode()).isEqualTo(200);
    }

    @Test
    void pagingIsStableWithManyRowsOnTheSameDateAndTotalsCoverTheWholeFilteredSet() {
        Family f = family("paging");
        Set<String> created = new LinkedHashSet<>();
        for (int i = 0; i < 23; i++) { // 23 rows on ONE date, plus older and newer rows
            created.add(api.expense(f.admin(), f.gid(), 10 + i, GROCERIES, "2026-11-10", "same day " + i).path("id").asText());
        }
        created.add(api.expense(f.admin(), f.gid(), 1000, GROCERIES, "2026-11-12", "newest").path("id").asText());
        created.add(api.income(f.admin(), f.gid(), 2000, SALARY, "2026-11-01", "oldest").path("id").asText());

        JsonNode first = list(f, f.admin(), "size=10");
        assertThat(first.path("page").asInt()).isZero();
        assertThat(first.path("size").asInt()).isEqualTo(10);
        assertThat(first.path("totalCount").asInt()).isEqualTo(25);
        assertThat(first.path("totalPages").asInt()).isEqualTo(3);
        assertThat(first.path("hasNext").asBoolean()).isTrue();
        assertThat(first.path("items").get(0).path("description").asText()).isEqualTo("newest");

        List<String> all = new ArrayList<>();
        for (int p = 0; p < 3; p++) {
            JsonNode page = list(f, f.admin(), "size=10&page=" + p);
            all.addAll(ids(page));
            // totals are the same on every page and cover all 25 rows
            assertThat(page.path("totals").path("count").asInt()).isEqualTo(25);
            assertThat(page.path("totals").path("expense").decimalValue()).isEqualByComparingTo("1483");
        }
        assertThat(all).hasSize(25).doesNotHaveDuplicates();
        assertThat(new LinkedHashSet<>(all)).isEqualTo(created);
        // the order is txnDate desc then id desc, identical on every call
        List<String> again = new ArrayList<>();
        for (int p = 0; p < 3; p++) {
            again.addAll(ids(list(f, f.admin(), "size=10&page=" + p)));
        }
        assertThat(again).isEqualTo(all);
        List<String> sameDayIds = all.subList(1, 24);
        List<String> sorted = new ArrayList<>(sameDayIds);
        sorted.sort(java.util.Comparator.reverseOrder());
        assertThat(sameDayIds).isEqualTo(sorted);

        JsonNode last = list(f, f.admin(), "size=10&page=2");
        assertThat(last.path("items")).hasSize(5);
        assertThat(last.path("hasNext").asBoolean(true)).isFalse();
        JsonNode beyond = list(f, f.admin(), "size=10&page=3");
        assertThat(beyond.path("items")).isEmpty();
        assertThat(beyond.path("totalCount").asInt()).isEqualTo(25);
        assertThat(list(f, f.admin(), "").path("size").asInt()).isEqualTo(20); // default page size
        assertThat(list(f, f.admin(), "").path("items")).hasSize(20);
    }

    @Test
    void totalsAndDayTotalsCoverTheWholeFilteredSetNotJustThePage() {
        Family f = family("totals");
        api.expense(f.admin(), f.gid(), "10.10", GROCERIES, "2026-11-10", "a");
        api.expense(f.admin(), f.gid(), "20.20", GROCERIES, "2026-11-10", "b");
        api.income(f.admin(), f.gid(), "100.00", SALARY, "2026-11-10", "c");
        api.expense(f.admin(), f.gid(), "5.00", FUEL, "2026-11-09", "d");
        api.income(f.admin(), f.gid(), "1.00", SALARY, "2026-11-08", "e");

        JsonNode all = list(f, f.viewer(), "size=1");
        assertThat(all.path("items")).hasSize(1);
        assertThat(all.path("totals").path("expense").decimalValue()).isEqualByComparingTo("35.30");
        assertThat(all.path("totals").path("income").decimalValue()).isEqualByComparingTo("101.00");
        assertThat(all.path("totals").path("net").decimalValue()).isEqualByComparingTo("65.70");
        assertThat(all.path("totals").path("count").asInt()).isEqualTo(5);
        // the single item is on 2026-11-10; its day total is the WHOLE day although two other rows are on another page
        assertThat(all.path("dayTotals")).hasSize(1);
        JsonNode day = all.path("dayTotals").get(0);
        assertThat(day.path("date").asText()).isEqualTo("2026-11-10");
        assertThat(day.path("expense").decimalValue()).isEqualByComparingTo("30.30");
        assertThat(day.path("income").decimalValue()).isEqualByComparingTo("100.00");
        assertThat(day.path("net").decimalValue()).isEqualByComparingTo("69.70");

        JsonNode wide = list(f, f.viewer(), "");
        assertThat(wide.path("dayTotals")).hasSize(3);
        assertThat(wide.path("dayTotals").get(0).path("date").asText()).isEqualTo("2026-11-10"); // newest day first
        assertThat(wide.path("dayTotals").get(2).path("date").asText()).isEqualTo("2026-11-08");
        assertThat(wide.path("dayTotals").get(1).path("net").decimalValue()).isEqualByComparingTo("-5.00");

        // totals follow the filters
        JsonNode exp = list(f, f.viewer(), "type=EXPENSE");
        assertThat(exp.path("totals").path("income").decimalValue()).isEqualByComparingTo("0");
        assertThat(exp.path("totals").path("expense").decimalValue()).isEqualByComparingTo("35.30");
        assertThat(exp.path("totals").path("net").decimalValue()).isEqualByComparingTo("-35.30");
        JsonNode ranged = list(f, f.viewer(), "from=2026-11-09&to=2026-11-09");
        assertThat(ranged.path("totals").path("expense").decimalValue()).isEqualByComparingTo("5.00");
        // an empty result has zero totals and no days
        JsonNode none = list(f, f.viewer(), "q=zzz");
        assertThat(none.path("totalCount").asInt()).isZero();
        assertThat(none.path("totalPages").asInt()).isZero();
        assertThat(none.path("totals").path("net").decimalValue()).isEqualByComparingTo("0");
        assertThat(none.path("dayTotals")).isEmpty();
        // search filters the day totals as well
        JsonNode q = list(f, f.viewer(), "q=a&type=EXPENSE&size=5");
        assertThat(q.path("dayTotals").get(0).path("expense").decimalValue()).isEqualByComparingTo("10.10");
    }

    @Test
    void listIsOnlyInTheCallersGroupAndAnyMemberSeesEveryonesTransactions() {
        Family f = family("shared");
        Family g = family("shared-other");
        api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-11-10", "mine-admin");
        api.expense(f.editor(), f.gid(), 20, GROCERIES, "2026-11-10", "mine-editor");
        api.expense(g.admin(), g.gid(), 30, GROCERIES, "2026-11-10", "other group");
        assertThat(descriptions(list(f, f.viewer(), ""))).containsExactlyInAnyOrder("mine-admin", "mine-editor");
        assertThat(list(f, f.editor(), "").path("totals").path("expense").decimalValue()).isEqualByComparingTo("30");
        assertThat(descriptions(list(g, g.viewer(), ""))).containsExactly("other group");
    }

    // ---- update / version / roles -----------------------------------------------------------------------------------

    @Test
    void patchUpdatesFieldsBumpsTheVersionAndRejectsStaleVersions() throws SQLException {
        Family f = family("patch");
        JsonNode t = api.expense(f.editor(), f.gid(), "10.00", GROCERIES, "2026-11-10", "first");
        String id = t.path("id").asText();
        assertThat(t.path("version").asLong()).isZero();

        var r1 = patch(f, f.editor(), id, body("version", 0, "amount", "12.345".substring(0, 5), "description", "second"));
        assertThat(r1.statusCode()).as(r1.body()).isEqualTo(200);
        assertThat(message(r1)).isEqualTo("Transaction updated");
        assertThat(data(r1).path("amount").decimalValue()).isEqualByComparingTo("12.34");
        assertThat(data(r1).path("description").asText()).isEqualTo("second");
        assertThat(data(r1).path("version").asLong()).isEqualTo(1);
        assertThat(data(r1).path("createdBy").path("id").asText()).isEqualTo(f.editor().id().toString());

        var stale = patch(f, f.editor(), id, body("version", 0, "amount", 99));
        assertFailure(stale, 409);
        assertThat(message(stale)).isEqualTo("This transaction was changed by someone else. Reload it and try again");
        assertThat(api.text("select amount::text from transactions where id = ?::uuid", id)).isEqualTo("12.34");

        var r2 = patch(f, f.editor(), id, body("version", 1, "categoryId", MILK, "txnDate", "2026-11-11", "description", "  "));
        assertThat(r2.statusCode()).as(r2.body()).isEqualTo(200);
        assertThat(data(r2).path("categoryId").asText()).isEqualTo(MILK);
        assertThat(data(r2).path("txnDate").asText()).isEqualTo("2026-11-11");
        assertThat(data(r2).path("description").isNull()).isTrue(); // blank clears
        assertThat(data(r2).path("version").asLong()).isEqualTo(2);

        // absent fields stay as they are
        var r3 = patch(f, f.editor(), id, body("version", 2, "amount", 5));
        assertThat(data(r3).path("categoryId").asText()).isEqualTo(MILK);
        assertThat(data(r3).path("txnDate").asText()).isEqualTo("2026-11-11");
        assertThat(api.scalar("select version from transactions where id = ?::uuid", id)).isEqualTo(3);
        assertThat(api.scalar("select count(*) from transactions where id = ?::uuid and updated_at >= created_at", id)).isEqualTo(1);

        // GET returns the current version, which is what the next PATCH must carry
        assertThat(data(api.get(txns(f.gid()) + "/" + id, f.editor())).path("version").asLong()).isEqualTo(3);
    }

    @Test
    void patchValidation() {
        Family f = family("patchval");
        JsonNode t = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-11-10", "x");
        String id = t.path("id").asText();
        assertFailure(patch(f, f.admin(), id, body("amount", 5)), 400);                                   // no version
        assertFailure(patch(f, f.admin(), id, body("version", 0)), 400);                                   // nothing to update
        assertThat(message(patch(f, f.admin(), id, body("version", 0)))).isEqualTo("Provide a field to update");
        assertFailure(patch(f, f.admin(), id, body("version", 0, "amount", 0)), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "amount", "1.001")), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "amount", "100000000.01")), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "txnDate", "1999-01-01")), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "txnDate", LocalDate.now().plusYears(1).plusDays(1).toString())), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "description", "a".repeat(501))), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "description", "a\nb")), 400);
        assertFailure(patch(f, f.admin(), id, body("version", 0, "categoryId", SALARY)), 400);            // wrong type
        assertFailure(patch(f, f.admin(), id, body("version", 0, "categoryId", "00000000-0000-0000-0000-0000000000ff")), 404);
        var typeChange = patch(f, f.admin(), id, body("version", 0, "type", "INCOME"));
        assertFailure(typeChange, 400);
        assertThat(message(typeChange)).isEqualTo("The type of a transaction cannot be changed. Delete it and add a new one");
        assertThat(patch(f, f.admin(), id, body("version", 0, "type", "expense", "amount", 11)).statusCode()).isEqualTo(200); // same type is fine
        assertFailure(patch(f, f.admin(), id, body("version", "abc", "amount", 5)), 400);
        // nothing was changed by the failed calls except the one success
        assertThat(data(api.get(txns(f.gid()) + "/" + id, f.admin())).path("version").asLong()).isEqualTo(1);
    }

    @Test
    void rolesViewerReadsOnlyEditorChangesOwnAdminChangesAll() throws SQLException {
        Family f = family("roles");
        JsonNode byAdmin = api.expense(f.admin(), f.gid(), 10, GROCERIES, "2026-11-10", "admin row");
        JsonNode byEditor = api.expense(f.editor(), f.gid(), 20, GROCERIES, "2026-11-10", "editor row");
        String adminRow = byAdmin.path("id").asText();
        String editorRow = byEditor.path("id").asText();

        // viewer: reads fine, every write is 403 (also for a transaction that does not exist, group role comes first)
        assertThat(api.get(txns(f.gid()), f.viewer()).statusCode()).isEqualTo(200);
        assertThat(api.get(txns(f.gid()) + "/" + adminRow, f.viewer()).statusCode()).isEqualTo(200);
        assertThat(api.get(txns(f.gid()) + "/summary?from=2026-11-01&to=2026-11-30", f.viewer()).statusCode()).isEqualTo(200);
        assertFailure(post(f, f.viewer(), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", null)), 403);
        assertFailure(patch(f, f.viewer(), adminRow, body("version", 0, "amount", 1)), 403);
        assertFailure(api.delete(txns(f.gid()) + "/" + adminRow, f.viewer()), 403);
        assertFailure(api.delete(txns(f.gid()) + "/00000000-0000-0000-0000-0000000000aa", f.viewer()), 403);

        // editor: own row yes, someone else's row 403
        assertThat(patch(f, f.editor(), editorRow, body("version", 0, "amount", 21)).statusCode()).isEqualTo(200);
        var foreignEdit = patch(f, f.editor(), adminRow, body("version", 0, "amount", 1));
        assertFailure(foreignEdit, 403);
        assertThat(message(foreignEdit)).isEqualTo("You can only change your own transactions");
        assertFailure(api.delete(txns(f.gid()) + "/" + adminRow, f.editor()), 403);
        assertThat(api.text("select amount::text from transactions where id = ?::uuid", adminRow)).isEqualTo("10.00");
        assertThat(data(api.get(txns(f.gid()) + "/" + adminRow, f.editor())).path("canModify").asBoolean(true)).isFalse();
        assertThat(data(api.get(txns(f.gid()) + "/" + editorRow, f.editor())).path("canModify").asBoolean()).isTrue();

        // admin: any row
        assertThat(patch(f, f.admin(), editorRow, body("version", 1, "amount", 22)).statusCode()).isEqualTo(200);
        assertThat(data(api.get(txns(f.gid()) + "/" + editorRow, f.admin())).path("canModify").asBoolean()).isTrue();
        assertThat(api.delete(txns(f.gid()) + "/" + editorRow, f.admin()).statusCode()).isEqualTo(200);
        // editor deletes own row
        JsonNode own = api.expense(f.editor(), f.gid(), 3, GROCERIES, "2026-11-10", "to delete");
        assertThat(api.delete(txns(f.gid()) + "/" + own.path("id").asText(), f.editor()).statusCode()).isEqualTo(200);

        // a demoted editor loses the right on their own rows
        JsonNode demoted = api.expense(f.editor(), f.gid(), 4, GROCERIES, "2026-11-10", "before demotion");
        api.patch("/groups/" + f.gid() + "/members/" + f.editor().id(), Map.of("role", "VIEWER"), f.admin());
        assertFailure(patch(f, f.editor(), demoted.path("id").asText(), body("version", 0, "amount", 1)), 403);
        assertFailure(api.delete(txns(f.gid()) + "/" + demoted.path("id").asText(), f.editor()), 403);
    }

    // ---- delete (soft) ----------------------------------------------------------------------------------------------

    @Test
    void deleteIsSoftExcludedEverywhereAndASecondDeleteIs404() throws SQLException {
        Family f = family("delete");
        JsonNode keep = api.expense(f.admin(), f.gid(), "10.00", GROCERIES, "2026-11-10", "keep");
        JsonNode gone = api.expense(f.admin(), f.gid(), "90.00", GROCERIES, "2026-11-10", "gone");
        String goneId = gone.path("id").asText();

        var del = api.delete(txns(f.gid()) + "/" + goneId, f.admin());
        assertThat(del.statusCode()).as(del.body()).isEqualTo(200);
        assertThat(message(del)).isEqualTo("Transaction deleted");
        assertThat(api.text("select deleted_by::text from transactions where id = ?::uuid", goneId)).isEqualTo(f.admin().id().toString());
        assertThat(api.scalar("select count(*) from transactions where id = ?::uuid and deleted_at is not null", goneId)).isEqualTo(1); // soft: the row stays

        assertFailure(api.delete(txns(f.gid()) + "/" + goneId, f.admin()), 404);                                      // idempotent-safe
        assertFailure(api.get(txns(f.gid()) + "/" + goneId, f.admin()), 404);
        assertFailure(patch(f, f.admin(), goneId, body("version", 0, "amount", 1)), 404);
        assertThat(message(api.get(txns(f.gid()) + "/" + goneId, f.admin()))).isEqualTo("Transaction not found");

        JsonNode page = list(f, f.viewer(), "");
        assertThat(descriptions(page)).containsExactly("keep");
        assertThat(page.path("totalCount").asInt()).isEqualTo(1);
        assertThat(page.path("totals").path("expense").decimalValue()).isEqualByComparingTo("10");
        assertThat(page.path("dayTotals").get(0).path("expense").decimalValue()).isEqualByComparingTo("10");
        assertThat(list(f, f.viewer(), "q=gone").path("totalCount").asInt()).isZero();
        assertThat(list(f, f.viewer(), "categoryId=" + GROCERIES).path("totals").path("expense").decimalValue()).isEqualByComparingTo("10");
        JsonNode sum = data(api.get(txns(f.gid()) + "/summary?from=2026-11-01&to=2026-11-30", f.viewer()));
        assertThat(sum.path("totals").path("expense").decimalValue()).isEqualByComparingTo("10");
        assertThat(sum.path("totals").path("count").asInt()).isEqualTo(1);
        assertThat(keep.path("id").asText()).isNotEqualTo(goneId);
    }

    // ---- summary ----------------------------------------------------------------------------------------------------

    @Test
    void summaryByTypeAndEffectiveCategoryForAnInclusiveRange() {
        Family f = family("summary");
        api.patch(cats(f.gid()) + "/" + FUEL, body("displayName", "Petrol"), f.admin());
        api.expense(f.admin(), f.gid(), "100.00", GROCERIES, "2026-11-01", null);
        api.expense(f.admin(), f.gid(), "50.50", GROCERIES, "2026-11-30", null);
        api.expense(f.admin(), f.gid(), "30.00", MILK, "2026-11-15", null);
        api.expense(f.admin(), f.gid(), "400.00", FUEL, "2026-11-20", null);
        api.expense(f.admin(), f.gid(), "999.00", FUEL, "2026-10-31", null);   // outside
        api.expense(f.admin(), f.gid(), "999.00", FUEL, "2026-12-01", null);   // outside
        api.income(f.admin(), f.gid(), "5000.00", SALARY, "2026-11-01", null);
        api.income(f.admin(), f.gid(), "250.00", BUSINESS, "2026-11-30", null);

        var r = api.get(txns(f.gid()) + "/summary?from=2026-11-01&to=2026-11-30", f.viewer());
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        JsonNode s = data(r);
        assertThat(s.path("from").asText()).isEqualTo("2026-11-01");
        assertThat(s.path("to").asText()).isEqualTo("2026-11-30");
        assertThat(s.path("totals").path("expense").decimalValue()).isEqualByComparingTo("580.50");
        assertThat(s.path("totals").path("income").decimalValue()).isEqualByComparingTo("5250.00");
        assertThat(s.path("totals").path("net").decimalValue()).isEqualByComparingTo("4669.50");
        assertThat(s.path("totals").path("count").asInt()).isEqualTo(6);
        JsonNode cs = s.path("categories");
        assertThat(cs).hasSize(5);
        // expense first, largest first, then income largest first
        assertThat(cs.get(0).path("categoryName").asText()).isEqualTo("Petrol");
        assertThat(cs.get(0).path("amount").decimalValue()).isEqualByComparingTo("400");
        assertThat(cs.get(0).path("parentCategoryId").asText()).isEqualTo(TRANSPORT);
        assertThat(cs.get(1).path("categoryName").asText()).isEqualTo("Groceries");
        assertThat(cs.get(1).path("amount").decimalValue()).isEqualByComparingTo("150.50");
        assertThat(cs.get(1).path("count").asInt()).isEqualTo(2);
        assertThat(cs.get(2).path("categoryName").asText()).isEqualTo("Milk & dairy");
        assertThat(cs.get(2).path("parentCategoryId").asText()).isEqualTo(GROCERIES);
        assertThat(cs.get(3).path("type").asText()).isEqualTo("INCOME");
        assertThat(cs.get(3).path("amount").decimalValue()).isEqualByComparingTo("5000");
        assertThat(cs.get(4).path("amount").decimalValue()).isEqualByComparingTo("250");
        assertThat(cs.get(0).has("categoryIcon")).isTrue();

        // single day, empty range, and validation
        JsonNode one = data(api.get(txns(f.gid()) + "/summary?from=2026-11-30&to=2026-11-30", f.viewer()));
        assertThat(one.path("totals").path("count").asInt()).isEqualTo(2);
        JsonNode empty = data(api.get(txns(f.gid()) + "/summary?from=2020-01-01&to=2020-01-31", f.viewer()));
        assertThat(empty.path("totals").path("net").decimalValue()).isEqualByComparingTo("0");
        assertThat(empty.path("categories")).isEmpty();
        assertFailure(api.get(txns(f.gid()) + "/summary?from=2026-11-30&to=2026-11-01", f.viewer()), 400);
        assertFailure(api.get(txns(f.gid()) + "/summary?from=2026-11-01", f.viewer()), 400);
        assertFailure(api.get(txns(f.gid()) + "/summary", f.viewer()), 400);
        assertFailure(api.get(txns(f.gid()) + "/summary?from=x&to=y", f.viewer()), 400);
    }

    @Test
    void anInvalidTransactionIdIs400AndAnUnknownOneIs404() {
        Family f = family("ids");
        assertFailure(api.get(txns(f.gid()) + "/not-a-uuid", f.admin()), 400);
        assertFailure(api.get(txns(f.gid()) + "/00000000-0000-0000-0000-0000000000aa", f.admin()), 404);
        assertFailure(api.delete(txns(f.gid()) + "/00000000-0000-0000-0000-0000000000aa", f.admin()), 404);
        assertFailure(patch(f, f.admin(), "00000000-0000-0000-0000-0000000000aa", body("version", 0, "amount", 1)), 404);
        assertThat(api.call("GET", txns(f.gid()), null, null).statusCode()).isEqualTo(401);
        assertThat(api.call("POST", txns(f.gid()), body("type", "EXPENSE"), null).statusCode()).isEqualTo(401);
    }
}
