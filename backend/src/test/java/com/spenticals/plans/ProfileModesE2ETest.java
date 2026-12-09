package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static com.spenticals.plans.PlansApi.json;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Online profiles: verified-email registration, uploading an offline profile, and deleting the account. */
class ProfileModesE2ETest {

    private static PlansApi api;

    @BeforeAll
    static void start() throws Exception {
        api = PlansApi.start("--spenticals.security.require-verified-email=true",
                "--spenticals.security.expose-dev-codes=true");
    }

    @AfterAll
    static void stop() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    // ---- registration ------------------------------------------------------------------------------------------

    @Test
    void registrationNeedsProofOfThatEmail() {
        String email = email("proof");
        assertThat(register(email, null).statusCode()).isEqualTo(400);
        assertThat(register(email, "made-up").statusCode()).isEqualTo(400);
        // a proof for another address does not count
        assertThat(register(email, proof(email("other"))).statusCode()).isEqualTo(400);

        String token = proof(email);
        assertThat(register(email, token).statusCode()).isEqualTo(201);
        // single use
        assertThat(register(email, token).statusCode()).isEqualTo(400);
    }

    // ---- upload ------------------------------------------------------------------------------------------------

    @Test
    void uploadingAgainAddsNothingTwice() throws Exception {
        var person = person("upload");
        Map<String, Object> body = profile();

        var first = api.post("/users/me/import", body, person);
        assertThat(first.statusCode()).as(first.body()).isEqualTo(200);
        assertThat(data(first).path("transactionsAdded").asInt()).isEqualTo(2);
        assertThat(data(first).path("plansAdded").asInt()).isEqualTo(1);
        assertThat(data(first).path("categoriesAdded").asInt()).isEqualTo(2);

        var again = api.post("/users/me/import", body, person);
        assertThat(again.statusCode()).as(again.body()).isEqualTo(200);
        assertThat(data(again).path("categoriesAdded").asInt()).isZero();
        assertThat(count("transactions", person)).isEqualTo(2);
        assertThat(api.scalar("select count(*) from plans p join groups g on g.id = p.group_id "
                + "where g.owner_id = ?", person.id())).isEqualTo(1);
        // the expense is linked to the uploaded plan, the income is not
        assertThat(api.scalar("select count(*) from transactions where user_id = ? and plan_id is not null",
                person.id())).isEqualTo(1);
    }

    @Test
    void recurringRulesComeAlongAndNeverMoveBackwardsOnReUpload() throws Exception {
        var person = person("rules");
        Map<String, Object> body = profile();
        Map<String, Object> rule = new LinkedHashMap<>();
        rule.put("id", UUID.randomUUID());
        rule.put("categoryId", PlansApi.systemId("expense.groceries"));
        rule.put("type", "EXPENSE");
        rule.put("amount", "250.00");
        rule.put("frequency", "MONTHLY");
        rule.put("startDate", "2026-01-31");
        rule.put("lastCreated", "2026-11-30");
        body.put("recurring", List.of(rule));

        var first = api.post("/users/me/import", body, person);
        assertThat(first.statusCode()).as(first.body()).isEqualTo(200);
        assertThat(data(first).path("recurringAdded").asInt()).isEqualTo(1);

        rule.put("lastCreated", "2026-06-30"); // an older copy of the same phone
        assertThat(api.post("/users/me/import", body, person).statusCode()).isEqualTo(200);
        assertThat(api.scalar("select count(*) from recurring_rule where user_id = ?", person.id())).isEqualTo(1);
        assertThat(api.text("select last_created::text from recurring_rule where user_id = ?", person.id()))
                .isEqualTo("2026-11-30");

        assertThat(delete(person, PlansApi.PASSWORD).statusCode()).isEqualTo(200);
        assertThat(api.scalar("select count(*) from recurring_rule where user_id = ?", person.id())).isZero();
    }

    @Test
    void mergingKeepsTheAccountsPlanAndReusesCategoriesByName() throws Exception {
        var person = person("merge");
        api.post("/users/me/import", profile(), person);

        var second = api.post("/users/me/import", profile(), person); // another phone: other ids, same names

        assertThat(second.statusCode()).as(second.body()).isEqualTo(200);
        assertThat(data(second).path("plansSkipped").asInt()).isEqualTo(1);
        assertThat(data(second).path("categoriesAdded").asInt()).isZero();
        assertThat(data(second).path("categoriesMatched").asInt()).isEqualTo(2);
        assertThat(count("transactions", person)).isEqualTo(4);
    }

    @Test
    void aBadRowRejectsTheWholeUpload() throws Exception {
        var person = person("atomic");
        Map<String, Object> body = profile();
        body.put("transactions", List.of(txn(null, "EXPENSE", "10.00", "2026-11-05"),
                txn(UUID.randomUUID(), "EXPENSE", "10.00", "2026-11-05")));

        var r = api.post("/users/me/import", body, person);

        assertThat(r.statusCode()).as(r.body()).isEqualTo(400);
        assertThat(count("transactions", person)).isZero();
        assertThat(api.scalar("select count(*) from categories c join groups g on g.id = c.group_id "
                + "where g.owner_id = ?", person.id())).isZero();
    }

    // ---- deletion ----------------------------------------------------------------------------------------------

    @Test
    void deletingTheAccountRemovesItsDataAndFreesTheEmail() throws Exception {
        var person = person("delete");
        api.post("/users/me/import", profile(), person);

        assertThat(delete(person, "wrong-password").statusCode()).isEqualTo(400);
        var r = delete(person, PlansApi.PASSWORD);

        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        assertThat(api.get("/users/me", person).statusCode()).isEqualTo(401);
        assertThat(count("transactions", person)).isZero();
        assertThat(api.scalar("select count(*) from groups where owner_id = ?", person.id())).isZero();
        assertThat(api.scalar("select count(*) from users where lower(email) = ?", person.email())).isZero();
        assertThat(register(person.email(), proof(person.email())).statusCode()).isEqualTo(201);
    }

    @Test
    void sharedGroupsSurviveButASoleAdminMustHandOverFirst() throws Exception {
        var owner = person("owner");
        var friend = person("friend");
        JsonNode group = api.createGroup(owner, "Flat", "FAMILY");
        String groupId = group.path("id").asText();
        api.addMember(owner, group, friend, "EDITOR");
        var spent = api.post("/groups/" + groupId + "/transactions",
                Map.of("type", "EXPENSE", "amount", "50.00", "categoryId", PlansApi.systemId("expense.groceries")),
                owner);
        assertThat(spent.statusCode()).as(spent.body()).isEqualTo(201);

        var blocked = delete(owner, PlansApi.PASSWORD);
        assertThat(blocked.statusCode()).isEqualTo(409);
        assertThat(json(blocked).path("message").asText()).contains("Flat");

        api.patch("/groups/" + groupId + "/members/" + friend.id(), Map.of("role", "ADMIN"), owner);
        assertThat(delete(owner, PlansApi.PASSWORD).statusCode()).isEqualTo(200);

        assertThat(api.memberCount(groupId)).isEqualTo(1);
        assertThat(api.text("select owner_id::text from groups where id = ?::uuid", groupId))
                .isEqualTo(friend.id().toString());
        var list = api.get("/groups/" + groupId + "/transactions", friend);
        assertThat(list.body()).contains("Deleted user");
    }

    // ---- helpers -----------------------------------------------------------------------------------------------

    private static String email(String tag) {
        return tag + "-" + UUID.randomUUID().toString().substring(0, 8) + "@example.com";
    }

    private static String proof(String email) {
        var sent = api.call("POST", "/auth/otp/send", Map.of("destination", email), null);
        var verified = api.call("POST", "/auth/otp/verify",
                Map.of("destination", email, "otp", data(sent).path("devOtp").asText()), null);
        return data(verified).path("verificationToken").asText();
    }

    private static HttpResponse<String> register(String email, String token) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("email", email);
        body.put("password", PlansApi.PASSWORD);
        body.put("fullName", "Online Person");
        body.put("verificationToken", token);
        return api.call("POST", "/auth/register", body, null);
    }

    private static PlansApi.Person person(String tag) {
        String email = email(tag);
        var r = register(email, proof(email));
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        String access = data(r).path("accessToken").asText();
        var me = api.call("GET", "/users/me", null, access);
        return new PlansApi.Person(email, UUID.fromString(data(me).path("id").asText()), access);
    }

    private static HttpResponse<String> delete(PlansApi.Person p, String password) {
        return api.post("/users/me/delete", Map.of("password", password), p);
    }

    private static long count(String table, PlansApi.Person p) throws Exception {
        return api.scalar("select count(*) from " + table + " where user_id = ?", p.id());
    }

    private static Map<String, Object> txn(UUID categoryId, String type, String amount, String date) {
        Map<String, Object> t = new LinkedHashMap<>();
        t.put("id", UUID.randomUUID());
        t.put("categoryId", categoryId);
        t.put("type", type);
        t.put("amount", amount);
        t.put("txnDate", date);
        return t;
    }

    /** A custom category with a sub-category, one plan with a budget, one expense and one income. */
    private static Map<String, Object> profile() {
        UUID pets = UUID.randomUUID();
        UUID food = UUID.randomUUID();
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("categories", List.of(
                Map.of("id", food, "parentId", pets, "name", "Pet food", "type", "EXPENSE"),
                Map.of("id", pets, "name", "Pets", "type", "EXPENSE")));
        body.put("categorySettings", List.of(Map.of(
                "categoryId", PlansApi.systemId("expense.groceries"), "displayName", "Kirana", "hidden", false)));
        body.put("plans", List.of(Map.of("id", UUID.randomUUID(), "name", "November 2026 budget", "startDate", "2026-11-01",
                "totalAmount", "1000.00", "archived", false,
                "allocations", List.of(Map.of("categoryId", pets, "amount", "400.00")))));
        body.put("transactions", List.of(
                txn(food, "EXPENSE", "120.50", "2026-11-05"),
                txn(null, "INCOME", "5000.00", "2026-11-01")));
        return body;
    }
}
