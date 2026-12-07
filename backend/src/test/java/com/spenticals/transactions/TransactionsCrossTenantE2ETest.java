package com.spenticals.transactions;

import static com.spenticals.transactions.TransactionsApi.systemId;
import static com.spenticals.transactions.TransactionsApi.txnBody;
import static com.spenticals.transactions.TransactionsApi.txns;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.transactions.TransactionsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * Tenant isolation of transactions. User B has no relation to user A's group: every endpoint under A's group answers B
 * with the SAME 404 as for a group that never existed and changes nothing. A transaction or category id of group A used
 * under B's own group is a 404 as well, and B's own lists never contain A's rows.
 */
class TransactionsCrossTenantE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");

    private static TransactionsApi api;
    private static Person a;
    private static Person b;
    private static String gidA;
    private static String gidB;
    private static String txnA;
    private static String txnB;
    private static String customA;

    @BeforeAll
    static void start() throws SQLException {
        api = TransactionsApi.start();
        a = api.newPerson("txn-tenant-a");
        b = api.newPerson("txn-tenant-b");
        gidA = api.createGroup(a, "A family", "FAMILY").path("id").asText();
        gidB = api.createGroup(b, "B family", "FAMILY").path("id").asText();
        customA = api.createCategory(a, gidA, "A secret", "EXPENSE", null).path("id").asText();
        txnA = api.expense(a, gidA, "123.00", customA, "2026-11-05", "A private spending").path("id").asText();
        txnB = api.expense(b, gidB, "7.00", GROCERIES, "2026-11-05", "B own spending").path("id").asText();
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

    /** Every request a caller can send under group {@code g}, naming transaction {@code t} and category {@code c}. */
    private static Map<String, Function<Person, HttpResponse<String>>> requests(String g, String t, String c) {
        Map<String, Function<Person, HttpResponse<String>>> m = new LinkedHashMap<>();
        m.put("list", x -> api.get(txns(g), x));
        m.put("list filtered", x -> api.get(txns(g) + "?type=EXPENSE&from=2026-01-01&to=2026-12-31&q=a&size=5", x));
        m.put("create expense", x -> api.post(txns(g), txnBody("EXPENSE", 5, GROCERIES, "2026-11-06", "intruder"), x));
        m.put("create income", x -> api.post(txns(g), txnBody("INCOME", 5, systemId("income.salary"), "2026-11-06", "intruder"), x));
        m.put("get", x -> api.get(txns(g) + "/" + t, x));
        m.put("patch", x -> api.patch(txns(g) + "/" + t, body("version", 0, "amount", 1), x));
        m.put("delete", x -> api.delete(txns(g) + "/" + t, x));
        m.put("summary", x -> api.get(txns(g) + "/summary?from=2026-11-01&to=2026-11-30", x));
        return m;
    }

    private static String snapshot() throws SQLException {
        return api.scalar("select count(*) from transactions") + "/" + api.scalar("select count(*) from transactions where deleted_at is not null")
                + "/" + api.text("select string_agg(id::text || amount::text || coalesce(description,'') || version::text || type::text "
                        + "|| coalesce(category_id::text,'') || txn_date::text, ',' order by id) from transactions");
    }

    @Test
    void outsiderGetsTheSame404AsForAGhostGroupOnEveryEndpointAndChangesNothing() throws SQLException {
        String before = snapshot();
        String ghost = UUID.randomUUID().toString();
        var real = requests(gidA, txnA, customA);
        var fake = requests(ghost, txnA, customA);
        for (String name : real.keySet()) {
            HttpResponse<String> r = real.get(name).apply(b);
            HttpResponse<String> g = fake.get(name).apply(b);
            assertThat(r.statusCode()).as(name + ": " + r.body()).isEqualTo(404);
            assertThat(g.statusCode()).as(name).isEqualTo(404);
            assertThat(r.body()).as(name + " body identical to a ghost group").isEqualTo(g.body());
            assertThat(TransactionsApi.json(r).path("message").asText()).isEqualTo("Group not found");
        }
        assertThat(snapshot()).isEqualTo(before);
    }

    @Test
    void aTransactionIdOfAnotherGroupIs404UnderMyOwnGroupAndChangesNothing() throws SQLException {
        String before = snapshot();
        var reqs = requests(gidB, txnA, customA);
        for (String name : new String[] {"get", "patch", "delete"}) {
            HttpResponse<String> r = reqs.get(name).apply(b);
            assertThat(r.statusCode()).as(name + ": " + r.body()).isEqualTo(404);
            assertThat(TransactionsApi.json(r).path("message").asText()).isEqualTo("Transaction not found");
        }
        // the owner of the transaction cannot reach it through the wrong group either
        assertThat(api.get(txns(gidB) + "/" + txnA, a).statusCode()).isEqualTo(404); // A is no member of B's group
        assertThat(api.get(txns(gidA) + "/" + txnB, a).statusCode()).isEqualTo(404); // B's id under A's group
        assertThat(api.delete(txns(gidA) + "/" + txnB, a).statusCode()).isEqualTo(404);
        assertThat(snapshot()).isEqualTo(before);
    }

    @Test
    void aCategoryOfAnotherGroupCannotBeUsedOrFiltered() throws SQLException {
        String before = snapshot();
        var create = api.post(txns(gidB), txnBody("EXPENSE", 5, customA, "2026-11-06", null), b);
        assertThat(create.statusCode()).isEqualTo(404);
        assertThat(TransactionsApi.json(create).path("message").asText()).isEqualTo("Category not found");
        var move = api.patch(txns(gidB) + "/" + txnB, body("version", 0, "categoryId", customA), b);
        assertThat(move.statusCode()).isEqualTo(404);
        assertThat(api.get(txns(gidB) + "?categoryId=" + customA, b).statusCode()).isEqualTo(404);
        assertThat(snapshot()).isEqualTo(before);
    }

    @Test
    void listsAndSummariesOnlyContainTheCallersOwnGroup() {
        JsonNode listB = TransactionsApi.data(api.get(txns(gidB), b));
        assertThat(listB.path("totalCount").asInt()).isEqualTo(1);
        assertThat(listB.path("items").get(0).path("id").asText()).isEqualTo(txnB);
        assertThat(listB.path("totals").path("expense").decimalValue()).isEqualByComparingTo("7");
        assertThat(api.get(txns(gidB) + "?createdBy=" + a.id(), b).body()).contains("\"totalCount\":0");
        assertThat(api.get(txns(gidB) + "?q=private", b).body()).contains("\"totalCount\":0");
        JsonNode sumB = TransactionsApi.data(api.get(txns(gidB) + "/summary?from=2000-01-01&to=2030-12-31", b));
        assertThat(sumB.path("totals").path("expense").decimalValue()).isEqualByComparingTo("7");
        assertThat(sumB.path("totals").path("count").asInt()).isEqualTo(1);
        JsonNode listA = TransactionsApi.data(api.get(txns(gidA), a));
        assertThat(listA.path("totals").path("expense").decimalValue()).isEqualByComparingTo("123");
        assertThat(api.get(txns(gidA), a).body()).doesNotContain("B own spending");
    }

    @Test
    void aRoleInOneGroupNeverLeaksIntoAnotherGroup() {
        // B is ADMIN in B's group but has no role at all in A's group: a role elsewhere never leaks across tenants
        assertThat(api.get(txns(gidA), b).statusCode()).isEqualTo(404);
        assertThat(api.post(txns(gidA), txnBody("EXPENSE", 5, GROCERIES, "2026-11-06", null), b).statusCode()).isEqualTo(404);
    }
}
