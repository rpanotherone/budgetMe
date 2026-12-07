package com.spenticals.categories;

import static com.spenticals.categories.CategoriesApi.cats;
import static com.spenticals.categories.CategoriesApi.find;
import static com.spenticals.categories.CategoriesApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.categories.CategoriesApi.Person;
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
 * Tenant isolation of categories. User B has no relation to user A's group: every category endpoint under A's group
 * must answer B with the SAME 404 as for a group that never existed and must change nothing. A category id from
 * group A used under B's own group is a 404 too, and system rows can never be modified or deleted through any endpoint.
 */
class CategoriesCrossTenantE2ETest {

    private static CategoriesApi api;
    private static Person a;
    private static Person b;
    private static String gidA;
    private static String gidB;
    private static String customA; // custom category of group A
    private static String childA; // custom sub-category of group A under a system parent
    private static final String SYSTEM = systemId("expense.groceries");

    @BeforeAll
    static void start() throws SQLException {
        api = CategoriesApi.start();
        a = api.newPerson("cat-tenant-a");
        b = api.newPerson("cat-tenant-b");
        gidA = api.createGroup(a, "A family", "FAMILY").path("id").asText();
        gidB = api.createGroup(b, "B family", "FAMILY").path("id").asText();
        customA = api.createCategory(a, gidA, "A secret", "EXPENSE", null).path("id").asText();
        childA = api.createCategory(a, gidA, "A secret child", "EXPENSE", SYSTEM).path("id").asText();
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

    /** Every request B can send under group {@code g} (A's or a ghost group), naming category {@code c}. */
    private static Map<String, Function<Person, HttpResponse<String>>> requests(String g, String c) {
        Map<String, Function<Person, HttpResponse<String>>> m = new LinkedHashMap<>();
        m.put("list", p -> api.get(cats(g), p));
        m.put("list all flags", p -> api.get(cats(g) + "?includeHidden=true&includeArchived=true&type=INCOME", p));
        m.put("create", p -> api.post(cats(g), body("name", "Intruder", "type", "EXPENSE"), p));
        m.put("create child", p -> api.post(cats(g), body("name", "Intruder", "type", "EXPENSE", "parentId", c), p));
        m.put("patch", p -> api.patch(cats(g) + "/" + c, body("name", "Hacked"), p));
        m.put("patch system override", p -> api.patch(cats(g) + "/" + SYSTEM, body("displayName", "Hacked"), p));
        m.put("hide", p -> api.post(cats(g) + "/" + c + "/hide", null, p));
        m.put("hide system", p -> api.post(cats(g) + "/" + SYSTEM + "/hide", null, p));
        m.put("unhide", p -> api.post(cats(g) + "/" + c + "/unhide", null, p));
        m.put("archive", p -> api.post(cats(g) + "/" + c + "/archive", null, p));
        m.put("restore", p -> api.post(cats(g) + "/" + c + "/restore", null, p));
        m.put("delete", p -> api.delete(cats(g) + "/" + c, p));
        return m;
    }

    @Test
    void outsiderGetsTheIdenticalNotFoundAsForAGroupThatNeverExisted() {
        String ghost = UUID.randomUUID().toString();
        Map<String, Function<Person, HttpResponse<String>>> real = requests(gidA, customA);
        Map<String, Function<Person, HttpResponse<String>>> unknown = requests(ghost, customA);
        for (String name : real.keySet()) {
            HttpResponse<String> onReal = real.get(name).apply(b);
            HttpResponse<String> onGhost = unknown.get(name).apply(b);
            assertThat(onReal.statusCode()).as(name + ": " + onReal.body()).isEqualTo(404);
            assertThat(onGhost.statusCode()).as(name).isEqualTo(404);
            assertThat(CategoriesApi.json(onReal)).as(name).isEqualTo(CategoriesApi.json(onGhost));
            assertThat(CategoriesApi.json(onReal).path("message").asText()).isEqualTo("Group not found");
        }
    }

    @Test
    void outsiderChangedNothingInGroupA() throws Exception {
        long settingsA = api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", gidA);
        long settingsB = api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", gidB);
        requests(gidA, customA).values().forEach(r -> r.apply(b));
        requests(gidA, childA).values().forEach(r -> r.apply(b));
        assertThat(api.text("select name from categories where id = ?::uuid", customA)).isEqualTo("A secret");
        assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid", gidA)).isEqualTo(2);
        assertThat(api.scalar("select count(*) from categories where name = 'Intruder'")).isZero();
        assertThat(api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", gidA)).isEqualTo(settingsA);
        assertThat(api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", gidB)).isEqualTo(settingsB);
        assertThat(api.scalar("select count(*) from categories where id = ?::uuid and archived_at is null", customA)).isEqualTo(1);
    }

    @Test
    void aCategoryIdFromGroupAUsedUnderGroupBIsNotFoundOnEveryEndpoint() throws Exception {
        for (String foreign : new String[] {customA, childA}) {
            HttpResponse<String> patch = api.patch(cats(gidB) + "/" + foreign, body("name", "Hacked"), b);
            assertThat(patch.statusCode()).as(patch.body()).isEqualTo(404);
            assertThat(CategoriesApi.json(patch).path("message").asText()).isEqualTo("Category not found");
            for (String action : new String[] {"hide", "unhide", "archive", "restore"}) {
                assertThat(api.post(cats(gidB) + "/" + foreign + "/" + action, null, b).statusCode()).as(action).isEqualTo(404);
            }
            assertThat(api.delete(cats(gidB) + "/" + foreign, b).statusCode()).isEqualTo(404);
            // as a parent of a new category
            HttpResponse<String> child = api.post(cats(gidB), body("name", "Sneaky", "type", "EXPENSE", "parentId", foreign), b);
            assertThat(child.statusCode()).as(child.body()).isEqualTo(404);
        }
        assertThat(api.text("select name from categories where id = ?::uuid", customA)).isEqualTo("A secret");
        assertThat(api.scalar("select count(*) from categories where name = 'Sneaky'")).isZero();
    }

    @Test
    void anotherGroupsCustomCategoriesNeverAppearInAList() {
        for (String flags : new String[] {"", "?includeHidden=true", "?includeArchived=true", "?type=EXPENSE"}) {
            String json = CategoriesApi.json(api.get(cats(gidB) + flags, b)).toString();
            assertThat(json).doesNotContain("A secret");
        }
        assertThat(find(CategoriesApi.data(api.get(cats(gidA) + "?includeHidden=true", a)).path("categories"), "A secret")).isNotNull();
        assertThat(find(CategoriesApi.data(api.get(cats(gidA) + "?includeHidden=true", a)).path("categories"), "A secret child")).isNotNull();
    }

    @Test
    void personalGroupsOfDifferentUsersAreIsolatedToo() {
        String personalA = api.personalGroupId(a);
        api.createCategory(a, personalA, "Private A", "INCOME", null);
        assertThat(api.get(cats(personalA), b).statusCode()).isEqualTo(404);
        assertThat(api.post(cats(personalA), body("name", "X", "type", "INCOME"), b).statusCode()).isEqualTo(404);
        assertThat(CategoriesApi.json(api.get(cats(api.personalGroupId(b)), b)).toString()).doesNotContain("Private A");
    }

    @Test
    void anOutsiderWhoLaterJoinsAsViewerReadsButStillCannotWrite() {
        Person c = api.newPerson("cat-tenant-c");
        JsonNode groupA = CategoriesApi.data(api.get("/groups/" + gidA, a));
        api.addMember(a, groupA, c, null);
        assertThat(api.get(cats(gidA), c).statusCode()).isEqualTo(200);
        assertThat(api.post(cats(gidA), body("name", "C tries", "type", "EXPENSE"), c).statusCode()).isEqualTo(403);
        // and that membership gives nothing in B's group
        assertThat(api.get(cats(gidB), c).statusCode()).isEqualTo(404);
    }

    @Test
    void systemRowsCannotBeModifiedOrDeletedThroughAnyEndpointEvenByAnAdminOfTheGroup() throws Exception {
        String before = api.text("select string_agg(id::text || name || coalesce(icon,'') || coalesce(color,'') || coalesce(parent_id::text,'') "
                + "|| type::text || sort_order || coalesce(archived_at::text,''), ',' order by id) from categories where group_id is null");
        long count = api.scalar("select count(*) from categories where group_id is null");

        String p = cats(gidA);
        for (String key : new String[] {"expense.groceries", "expense.groceries.milk_dairy", "income.salary"}) {
            String id = systemId(key);
            assertThat(api.patch(p + "/" + id, body("name", "Renamed"), a).statusCode()).isEqualTo(400);
            assertThat(api.patch(p + "/" + id, body("parentId", systemId("expense.travel")), a).statusCode()).isEqualTo(400);
            assertThat(api.patch(p + "/" + id, body("makeTopLevel", true), a).statusCode()).isEqualTo(400);
            assertThat(api.post(p + "/" + id + "/archive", null, a).statusCode()).isEqualTo(409);
            assertThat(api.post(p + "/" + id + "/restore", null, a).statusCode()).isEqualTo(409);
            assertThat(api.delete(p + "/" + id, a).statusCode()).isEqualTo(409);
            // allowed: group-local overrides and hide, which touch only category_group_settings
            assertThat(api.patch(p + "/" + id, body("displayName", "Mine " + key, "icon", "home", "color", "#112233"), a).statusCode()).isEqualTo(200);
            assertThat(api.post(p + "/" + id + "/hide", null, a).statusCode()).isEqualTo(200);
        }
        // B's custom category as a "parent" for a system row cannot happen: system rows are never re-parented
        assertThat(api.scalar("select count(*) from categories where group_id is null")).isEqualTo(count);
        assertThat(api.text("select string_agg(id::text || name || coalesce(icon,'') || coalesce(color,'') || coalesce(parent_id::text,'') "
                + "|| type::text || sort_order || coalesce(archived_at::text,''), ',' order by id) from categories where group_id is null"))
                .isEqualTo(before);
        // group B still sees the originals
        JsonNode inB = CategoriesApi.data(api.get(cats(gidB), b));
        assertThat(find(inB.path("categories"), "Groceries").path("overridden").asBoolean(true)).isFalse();
        assertThat(find(inB.path("categories"), "Mine expense.groceries")).isNull();
    }

    @Test
    void overridesOfGroupAAreInvisibleToGroupB() throws Exception {
        api.patch(cats(gidA) + "/" + systemId("expense.travel"), body("displayName", "Yatra"), a);
        api.post(cats(gidA) + "/" + systemId("expense.dining") + "/hide", null, a);
        JsonNode inB = CategoriesApi.data(api.get(cats(gidB), b));
        assertThat(find(inB.path("categories"), "Travel")).isNotNull();
        assertThat(find(inB.path("categories"), "Yatra")).isNull();
        assertThat(find(inB.path("categories"), "Dining out")).isNotNull();
    }
}
