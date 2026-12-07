package com.spenticals.categories;

import static com.spenticals.categories.CategoriesApi.cats;
import static com.spenticals.categories.CategoriesApi.find;
import static com.spenticals.categories.CategoriesApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.categories.CategoriesApi.Person;
import com.spenticals.categories.validator.CategoryColors;
import com.spenticals.categories.validator.CategoryIcons;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Categories API end to end: real app, real Postgres (scratch DB), every endpoint and rule of the module. */
class CategoriesApiE2ETest {

    private static CategoriesApi api;

    @BeforeAll
    static void start() throws SQLException {
        api = CategoriesApi.start();
    }

    @AfterAll
    static void stop() throws SQLException {
        if (api != null) {
            api.close();
        }
    }

    private static void assertFailure(HttpResponse<String> r, int status) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(status);
        JsonNode body = CategoriesApi.json(r);
        assertThat(body.path("success").asBoolean(true)).isFalse();
        assertThat(body.path("message").asText()).isNotBlank();
        assertThat(body.path("data").isNull()).isTrue();
    }

    private static String message(HttpResponse<String> r) {
        return CategoriesApi.json(r).path("message").asText();
    }

    private static JsonNode data(HttpResponse<String> r) {
        return CategoriesApi.data(r);
    }

    /** A fresh FAMILY group owned by a new person (ADMIN). */
    private record Family(Person admin, JsonNode group, String gid) {
    }

    private static Family family(String tag) {
        Person admin = api.newPerson(tag);
        JsonNode g = api.createGroup(admin, tag + " family", "FAMILY");
        return new Family(admin, g, g.path("id").asText());
    }

    private static JsonNode tree(Person p, String gid, String query) {
        var r = api.get(cats(gid) + query, p);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        return data(r);
    }

    private static Map<String, Object> body(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put((String) kv[i], kv[i + 1]);
        }
        return m;
    }

    // ---- listing -----------------------------------------------------------------------------------------------------

    @Test
    void everyGroupIncludingThePersonalOneSeesTheSeededDefaultTreeWithCounts() {
        Person a = api.newPerson("list");
        String personal = api.personalGroupId(a);
        for (String gid : List.of(personal, api.createGroup(a, "Fam", "FAMILY").path("id").asText())) {
            JsonNode t = tree(a, gid, "");
            assertThat(t.path("counts").path("EXPENSE").asInt()).isEqualTo(15);
            assertThat(t.path("counts").path("INCOME").asInt()).isEqualTo(6);
            assertThat(t.path("categories")).hasSize(21);
            JsonNode first = t.path("categories").get(0);
            assertThat(first.path("name").asText()).isEqualTo("Housing & rent");
            assertThat(first.path("isSystem").asBoolean()).isTrue();
            assertThat(first.path("type").asText()).isEqualTo("EXPENSE");
            assertThat(first.path("hidden").asBoolean(true)).isFalse();
            assertThat(first.path("archived").asBoolean(true)).isFalse();
            assertThat(first.path("overridden").asBoolean(true)).isFalse();
            assertThat(first.path("parentId").isNull()).isTrue();
            assertThat(first.path("childCount").asInt()).isEqualTo(3);
            assertThat(first.path("children")).hasSize(3);
            assertThat(first.path("children").get(0).path("parentId").asText()).isEqualTo(first.path("id").asText());
            assertThat(first.path("children").get(0).has("children")).isFalse();
            assertThat(first.path("icon").asText()).isEqualTo("home");
            assertThat(first.path("color").asText()).matches("#[0-9A-F]{6}");
            assertThat(first.path("defaultName").asText()).isEqualTo("Housing & rent");
        }
    }

    @Test
    void typeFilterReturnsOneTabButCountsStayForBothTabs() {
        Person a = api.newPerson("tabs");
        String gid = api.personalGroupId(a);
        JsonNode income = tree(a, gid, "?type=INCOME");
        assertThat(income.path("categories")).hasSize(6);
        assertThat(income.path("categories").get(0).path("name").asText()).isEqualTo("Salary");
        assertThat(income.path("counts").path("EXPENSE").asInt()).isEqualTo(15);
        assertThat(tree(a, gid, "?type=expense").path("categories")).hasSize(15);
        assertFailure(api.get(cats(gid) + "?type=SAVINGS", a), 400);
        assertFailure(api.get(cats(gid) + "?includeHidden=maybe", a), 400);
    }

    @Test
    void systemRowsAreInAStableDefinedOrderAndCustomOnesFollowAlphabetically() {
        Family f = family("order");
        api.createCategory(f.admin(), f.gid(), "zeta pets", "EXPENSE", null);
        api.createCategory(f.admin(), f.gid(), "Alpha pets", "EXPENSE", null);
        api.createCategory(f.admin(), f.gid(), "Mid pets", "EXPENSE", systemId("expense.groceries"));
        api.createCategory(f.admin(), f.gid(), "Aaa pets", "EXPENSE", systemId("expense.groceries"));
        JsonNode cats = tree(f.admin(), f.gid(), "?type=EXPENSE").path("categories");
        List<String> top = new ArrayList<>();
        cats.forEach(c -> top.add(c.path("name").asText()));
        assertThat(top.subList(0, 3)).containsExactly("Housing & rent", "Groceries", "Dining out");
        assertThat(top.subList(15, 17)).containsExactly("Alpha pets", "zeta pets");
        JsonNode groceries = find(cats, "Groceries");
        List<String> kids = new ArrayList<>();
        groceries.path("children").forEach(c -> kids.add(c.path("name").asText()));
        assertThat(kids).containsExactly("Vegetables & fruits", "Milk & dairy", "Kirana & staples", "Aaa pets", "Mid pets");
        assertThat(groceries.path("childCount").asInt()).isEqualTo(5);
    }

    // ---- create ------------------------------------------------------------------------------------------------------

    @Test
    void adminAndEditorCreateCustomCategoriesOwnedByTheGroupInThePersonalGroupToo() throws Exception {
        Family f = family("create");
        Person editor = api.newPerson("create-editor");
        api.addMember(f.admin(), f.group(), editor, "EDITOR");

        var r = api.post(cats(f.gid()), body("name", "  Pet care ", "type", "EXPENSE", "icon", "home", "color", "#ab12cd"), editor);
        assertThat(r.statusCode()).as(r.body()).isEqualTo(201);
        JsonNode c = data(r);
        assertThat(c.path("name").asText()).isEqualTo("Pet care");
        assertThat(c.path("isSystem").asBoolean(true)).isFalse();
        assertThat(c.path("type").asText()).isEqualTo("EXPENSE");
        assertThat(c.path("icon").asText()).isEqualTo("home");
        assertThat(c.path("color").asText()).isEqualTo("#AB12CD");
        assertThat(c.path("defaultName").isNull()).isTrue();
        assertThat(c.path("childCount").asInt()).isZero();
        String id = c.path("id").asText();
        assertThat(api.text("select group_id::text from categories where id = ?::uuid", id)).isEqualTo(f.gid());
        assertThat(api.scalar("select count(*) from categories where id = ?::uuid and not is_system and archived_at is null", id))
                .isEqualTo(1);
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Pet care")).isNotNull();

        String personal = api.personalGroupId(f.admin());
        assertThat(api.post(cats(personal), body("name", "Pocket money", "type", "INCOME"), f.admin()).statusCode()).isEqualTo(201);
        // not visible in the family group
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Pocket money")).isNull();
    }

    @Test
    void createWithoutIconAndColourStoresNull() {
        Family f = family("nulls");
        JsonNode c = api.createCategory(f.admin(), f.gid(), "Plain", "INCOME", null);
        assertThat(c.path("icon").isNull()).isTrue();
        assertThat(c.path("color").isNull()).isTrue();
        assertThat(c.path("type").asText()).isEqualTo("INCOME");
    }

    @Test
    void subCategoriesCanSitUnderSystemParentsAndOwnParentsOfTheSameType() {
        Family f = family("sub");
        JsonNode underSystem = api.createCategory(f.admin(), f.gid(), "Sweets", "EXPENSE", systemId("expense.groceries"));
        assertThat(underSystem.path("parentId").asText()).isEqualTo(systemId("expense.groceries"));
        JsonNode own = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null);
        JsonNode underOwn = api.createCategory(f.admin(), f.gid(), "Dog food", "EXPENSE", own.path("id").asText());
        assertThat(underOwn.path("parentId").asText()).isEqualTo(own.path("id").asText());
        JsonNode t = tree(f.admin(), f.gid(), "?type=EXPENSE").path("categories");
        assertThat(find(t, "Pets").path("children")).hasSize(1);
        assertThat(find(t, "Pets").path("childCount").asInt()).isEqualTo(1);
    }

    @Test
    void treeDepthIsExactlyTwoLevelsAndTypesMustMatch() {
        Family f = family("depth");
        JsonNode parent = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null);
        JsonNode child = api.createCategory(f.admin(), f.gid(), "Dog food", "EXPENSE", parent.path("id").asText());
        var grandchild = api.post(cats(f.gid()), body("name", "Dry", "type", "EXPENSE", "parentId", child.path("id").asText()), f.admin());
        assertFailure(grandchild, 400);
        assertThat(message(grandchild)).contains("two levels");
        // a system child cannot have children either
        assertFailure(api.post(cats(f.gid()), body("name", "X", "type", "EXPENSE", "parentId", systemId("expense.groceries.milk_dairy")), f.admin()), 400);
        // type mismatch with the parent
        var mismatch = api.post(cats(f.gid()), body("name", "Odd", "type", "INCOME", "parentId", parent.path("id").asText()), f.admin());
        assertFailure(mismatch, 400);
        assertThat(message(mismatch)).contains("same type");
        assertFailure(api.post(cats(f.gid()), body("name", "Odd", "type", "EXPENSE", "parentId", systemId("income.salary")), f.admin()), 400);
        // unknown parent
        assertFailure(api.post(cats(f.gid()), body("name", "Odd", "type", "EXPENSE", "parentId", java.util.UUID.randomUUID().toString()), f.admin()), 404);
    }

    @Test
    void namesAreUniqueAmongSiblingsCaseInsensitivelyIncludingSystemNames() {
        Family f = family("unique");
        var sys = api.post(cats(f.gid()), body("name", "groceries", "type", "EXPENSE"), f.admin());
        assertFailure(sys, 409);
        assertThat(message(sys)).contains("already exists");
        assertFailure(api.post(cats(f.gid()), body("name", " GROCERIES ", "type", "EXPENSE"), f.admin()), 409);
        // sub-category level: system sibling of the same parent
        assertFailure(api.post(cats(f.gid()), body("name", "milk & DAIRY", "type", "EXPENSE", "parentId", systemId("expense.groceries")), f.admin()), 409);

        api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null);
        assertFailure(api.post(cats(f.gid()), body("name", "pets", "type", "EXPENSE"), f.admin()), 409);
        // other type, other parent, other group are fine
        assertThat(api.post(cats(f.gid()), body("name", "Groceries", "type", "INCOME"), f.admin()).statusCode()).isEqualTo(201);
        assertThat(api.post(cats(f.gid()), body("name", "Pets", "type", "EXPENSE", "parentId", systemId("expense.groceries")), f.admin()).statusCode()).isEqualTo(201);
        Family other = family("unique-other");
        assertThat(api.post(cats(other.gid()), body("name", "Pets", "type", "EXPENSE"), other.admin()).statusCode()).isEqualTo(201);
    }

    @Test
    void createValidatesNameIconAndColourStrictly() throws Exception {
        Family f = family("valid");
        String p = cats(f.gid());
        for (Object bad : new Object[] {"", "   ", "x".repeat(101), "a\u0000b", "a\nb", "​"}) {
            assertFailure(api.post(p, body("name", bad, "type", "EXPENSE"), f.admin()), 400);
        }
        assertFailure(api.post(p, body("type", "EXPENSE"), f.admin()), 400);
        assertFailure(api.post(p, body("name", "A"), f.admin()), 400);
        assertFailure(api.post(p, body("name", "A", "type", "SAVINGS"), f.admin()), 400);
        assertFailure(api.post(p, body("name", "A", "type", "EXPENSE", "icon", "rocket"), f.admin()), 400);
        assertFailure(api.post(p, body("name", "A", "type", "EXPENSE", "icon", "Home"), f.admin()), 400);
        for (String bad : new String[] {"red", "#fff", "123456", "#12345G", "#1234567", " #123456"}) {
            assertFailure(api.post(p, body("name", "A", "type", "EXPENSE", "color", bad), f.admin()), 400);
        }
        assertFailure(api.post(p, "{broken", f.admin()), 400);
        assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid", f.gid())).isZero();

        int i = 0;
        for (String icon : CategoryIcons.KEYS) {
            assertThat(api.post(p, body("name", "Icon " + i++, "type", "EXPENSE", "icon", icon), f.admin()).statusCode()).isEqualTo(201);
        }
        for (String color : CategoryColors.PALETTE) {
            assertThat(api.post(p, body("name", "Color " + color, "type", "EXPENSE", "color", color), f.admin()).statusCode()).isEqualTo(201);
        }
        assertThat(api.post(p, body("name", "Unicode नाम 🐶", "type", "EXPENSE"), f.admin()).statusCode()).isEqualTo(201);
    }

    // ---- roles -------------------------------------------------------------------------------------------------------

    @Test
    void viewerCanReadButEveryWriteIs403AndChangesNothing() throws Exception {
        Family f = family("viewer");
        Person viewer = api.newPerson("viewer-member");
        api.addMember(f.admin(), f.group(), viewer, "VIEWER");
        JsonNode own = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null);
        String id = own.path("id").asText();
        String sys = systemId("expense.groceries");
        String p = cats(f.gid());

        assertThat(api.get(p, viewer).statusCode()).isEqualTo(200);
        assertThat(api.get(p + "?includeHidden=true&includeArchived=true", viewer).statusCode()).isEqualTo(200);
        assertFailure(api.post(p, body("name", "Nope", "type", "EXPENSE"), viewer), 403);
        assertFailure(api.patch(p + "/" + id, body("name", "Nope"), viewer), 403);
        assertFailure(api.patch(p + "/" + sys, body("displayName", "Nope"), viewer), 403);
        assertFailure(api.post(p + "/" + id + "/hide", null, viewer), 403);
        assertFailure(api.post(p + "/" + sys + "/hide", null, viewer), 403);
        assertFailure(api.post(p + "/" + sys + "/unhide", null, viewer), 403);
        assertFailure(api.post(p + "/" + id + "/archive", null, viewer), 403);
        assertFailure(api.post(p + "/" + id + "/restore", null, viewer), 403);
        assertFailure(api.delete(p + "/" + id, viewer), 403);

        assertThat(api.text("select name from categories where id = ?::uuid", id)).isEqualTo("Pets");
        assertThat(api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", f.gid())).isZero();
        assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid", f.gid())).isEqualTo(1);
        assertThat(api.scalar("select count(*) from categories where id = ?::uuid and archived_at is null", id)).isEqualTo(1);
    }

    @Test
    void editorMayDoEveryCategoryWrite() {
        Family f = family("editor");
        Person editor = api.newPerson("editor-member");
        api.addMember(f.admin(), f.group(), editor, "EDITOR");
        String p = cats(f.gid());
        String id = api.createCategory(editor, f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        assertThat(api.patch(p + "/" + id, body("name", "Pets 2"), editor).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + id + "/hide", null, editor).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + id + "/unhide", null, editor).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + systemId("expense.travel") + "/hide", null, editor).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + id + "/archive", null, editor).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + id + "/restore", null, editor).statusCode()).isEqualTo(200);
        assertThat(api.delete(p + "/" + id, editor).statusCode()).isEqualTo(200);
    }

    @Test
    void unauthenticatedCallsAre401() {
        Family f = family("anon");
        assertThat(api.call("GET", cats(f.gid()), null, null).statusCode()).isEqualTo(401);
        assertThat(api.call("POST", cats(f.gid()), body("name", "A", "type", "EXPENSE"), null).statusCode()).isEqualTo(401);
        assertThat(api.call("DELETE", cats(f.gid()) + "/" + systemId("expense.travel"), null, null).statusCode()).isEqualTo(401);
    }

    // ---- editing custom categories ---------------------------------------------------------------------------------

    @Test
    void patchEditsNameIconColourAndMovesWithinTheRules() {
        Family f = family("patch");
        String p = cats(f.gid());
        String pets = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String food = api.createCategory(f.admin(), f.gid(), "Food", "EXPENSE", null).path("id").asText();

        JsonNode r = data(api.patch(p + "/" + food, body("name", " Dog food ", "icon", "home", "color", "#aabbcc"), f.admin()));
        assertThat(r.path("name").asText()).isEqualTo("Dog food");
        assertThat(r.path("icon").asText()).isEqualTo("home");
        assertThat(r.path("color").asText()).isEqualTo("#AABBCC");

        // move under Pets, then back to top level
        assertThat(data(api.patch(p + "/" + food, body("parentId", pets), f.admin())).path("parentId").asText()).isEqualTo(pets);
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Pets").path("children")).hasSize(1);
        assertThat(data(api.patch(p + "/" + food, body("makeTopLevel", true), f.admin())).path("parentId").isNull()).isTrue();
        // move under a system parent
        assertThat(data(api.patch(p + "/" + food, body("parentId", systemId("expense.dining")), f.admin())).path("parentId").asText())
                .isEqualTo(systemId("expense.dining"));
        // blank clears icon and colour
        JsonNode cleared = data(api.patch(p + "/" + food, body("icon", "", "color", ""), f.admin()));
        assertThat(cleared.path("icon").isNull()).isTrue();
        assertThat(cleared.path("color").isNull()).isTrue();
    }

    @Test
    void patchRejectsBadInputAndIllegalMoves() throws Exception {
        Family f = family("patchbad");
        String p = cats(f.gid());
        String pets = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String dog = api.createCategory(f.admin(), f.gid(), "Dog", "EXPENSE", pets).path("id").asText();
        String home = api.createCategory(f.admin(), f.gid(), "Home", "EXPENSE", null).path("id").asText();
        String pay = api.createCategory(f.admin(), f.gid(), "Pay", "INCOME", null).path("id").asText();

        assertFailure(api.patch(p + "/" + home, body(), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("name", ""), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("icon", "rocket"), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("color", "blue"), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("displayName", "X"), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("parentId", pets, "makeTopLevel", true), f.admin()), 400);
        assertFailure(api.patch(p + "/" + home, body("parentId", home), f.admin()), 400); // own parent
        assertFailure(api.patch(p + "/" + home, body("parentId", dog), f.admin()), 400); // depth
        assertFailure(api.patch(p + "/" + home, body("parentId", pay), f.admin()), 400); // type
        assertFailure(api.patch(p + "/" + home, body("parentId", java.util.UUID.randomUUID().toString()), f.admin()), 404);
        assertFailure(api.patch(p + "/" + pets, body("parentId", home), f.admin()), 409); // pets has a child
        assertFailure(api.patch(p + "/" + home, body("name", "pets"), f.admin()), 409); // sibling name
        // moving into a place where the name already exists
        String dup = api.createCategory(f.admin(), f.gid(), "Dog", "EXPENSE", null).path("id").asText();
        assertFailure(api.patch(p + "/" + dup, body("parentId", pets), f.admin()), 409);
        assertThat(api.text("select name from categories where id = ?::uuid", home)).isEqualTo("Home");
    }

    // ---- system categories: override, hide ----------------------------------------------------------------------------

    @Test
    void systemCategoryOverrideIsPerGroupAndNeverChangesTheSharedRow() throws Exception {
        Family a = family("override-a");
        Family b = family("override-b");
        String sys = systemId("expense.groceries");
        String beforeName = api.text("select name || icon || color from categories where id = ?::uuid", sys);

        var r = api.patch(cats(a.gid()) + "/" + sys, body("displayName", " Food & kirana ", "icon", "restaurant", "color", "#ef4444"), a.admin());
        assertThat(r.statusCode()).as(r.body()).isEqualTo(200);
        JsonNode c = data(r);
        assertThat(c.path("name").asText()).isEqualTo("Food & kirana");
        assertThat(c.path("defaultName").asText()).isEqualTo("Groceries");
        assertThat(c.path("icon").asText()).isEqualTo("restaurant");
        assertThat(c.path("color").asText()).isEqualTo("#EF4444");
        assertThat(c.path("overridden").asBoolean()).isTrue();
        assertThat(c.path("isSystem").asBoolean()).isTrue();

        // A sees the override, B and the shared row do not
        JsonNode inA = find(tree(a.admin(), a.gid(), "").path("categories"), "Food & kirana");
        assertThat(inA.path("id").asText()).isEqualTo(sys);
        assertThat(find(tree(b.admin(), b.gid(), "").path("categories"), "Food & kirana")).isNull();
        assertThat(find(tree(b.admin(), b.gid(), "").path("categories"), "Groceries").path("overridden").asBoolean(true)).isFalse();
        assertThat(api.text("select name || icon || color from categories where id = ?::uuid", sys)).isEqualTo(beforeName);
        assertThat(api.scalar("select count(*) from category_group_settings where category_id = ?::uuid", sys)).isEqualTo(1);

        // partial update keeps the other overrides; blank removes just that one
        assertThat(data(api.patch(cats(a.gid()) + "/" + sys, body("color", "#10B981"), a.admin())).path("name").asText()).isEqualTo("Food & kirana");
        JsonNode reset = data(api.patch(cats(a.gid()) + "/" + sys, body("displayName", ""), a.admin()));
        assertThat(reset.path("name").asText()).isEqualTo("Groceries");
        assertThat(reset.path("icon").asText()).isEqualTo("restaurant");
        // everything removed: the settings row disappears
        data(api.patch(cats(a.gid()) + "/" + sys, body("icon", "", "color", ""), a.admin()));
        assertThat(api.scalar("select count(*) from category_group_settings where group_id = ?::uuid", a.gid())).isZero();
        assertThat(data(api.patch(cats(a.gid()) + "/" + sys, body("displayName", "Again"), a.admin())).path("overridden").asBoolean()).isTrue();
    }

    @Test
    void systemCategoryPatchAcceptsOnlyTheOverrideFieldsAndValidatesThem() {
        Family f = family("sysbad");
        String p = cats(f.gid()) + "/" + systemId("expense.groceries");
        assertFailure(api.patch(p, body("name", "Renamed"), f.admin()), 400);
        assertFailure(api.patch(p, body("parentId", systemId("expense.travel")), f.admin()), 400);
        assertFailure(api.patch(p, body("makeTopLevel", false), f.admin()), 400);
        assertFailure(api.patch(p, body(), f.admin()), 400);
        assertFailure(api.patch(p, body("displayName", "x".repeat(101)), f.admin()), 400);
        assertFailure(api.patch(p, body("icon", "rocket"), f.admin()), 400);
        assertFailure(api.patch(p, body("color", "#12"), f.admin()), 400);
        // the display name must stay unique among siblings (system and custom, ignoring case)
        assertFailure(api.patch(p, body("displayName", "TRAVEL"), f.admin()), 409);
        api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null);
        assertFailure(api.patch(p, body("displayName", "pets"), f.admin()), 409);
        // its own name in another case is fine
        assertThat(api.patch(p, body("displayName", "GROCERIES"), f.admin()).statusCode()).isEqualTo(200);
        // a renamed system category frees nothing: the original name stays reserved
        assertThat(api.patch(p, body("displayName", "Food"), f.admin()).statusCode()).isEqualTo(200);
        assertFailure(api.post(cats(f.gid()), body("name", "Food", "type", "EXPENSE"), f.admin()), 409);
        assertFailure(api.post(cats(f.gid()), body("name", "Groceries", "type", "EXPENSE"), f.admin()), 409);
    }

    @Test
    void hideAndUnhideSystemAndCustomCategoriesPerGroup() {
        Family a = family("hide-a");
        Family b = family("hide-b");
        String p = cats(a.gid());
        String sys = systemId("expense.travel");
        String own = api.createCategory(a.admin(), a.gid(), "Pets", "EXPENSE", null).path("id").asText();

        JsonNode h = data(api.post(p + "/" + sys + "/hide", null, a.admin()));
        assertThat(h.path("hidden").asBoolean()).isTrue();
        assertThat(data(api.post(p + "/" + own + "/hide", null, a.admin())).path("hidden").asBoolean()).isTrue();
        // hiding twice is fine
        assertThat(api.post(p + "/" + sys + "/hide", null, a.admin()).statusCode()).isEqualTo(200);

        JsonNode normal = tree(a.admin(), a.gid(), "?type=EXPENSE");
        assertThat(find(normal.path("categories"), "Travel")).isNull();
        assertThat(find(normal.path("categories"), "Pets")).isNull();
        assertThat(normal.path("counts").path("EXPENSE").asInt()).isEqualTo(14);
        JsonNode manage = tree(a.admin(), a.gid(), "?type=EXPENSE&includeHidden=true");
        assertThat(find(manage.path("categories"), "Travel").path("hidden").asBoolean()).isTrue();
        assertThat(find(manage.path("categories"), "Pets").path("hidden").asBoolean()).isTrue();
        assertThat(manage.path("counts").path("EXPENSE").asInt()).isEqualTo(16);
        // another group is unaffected
        assertThat(find(tree(b.admin(), b.gid(), "").path("categories"), "Travel")).isNotNull();

        // hiding a parent takes its children out of the normal list
        api.post(p + "/" + systemId("expense.dining") + "/hide", null, a.admin());
        assertThat(find(tree(a.admin(), a.gid(), "").path("categories"), "Restaurants")).isNull();
        assertThat(find(tree(a.admin(), a.gid(), "?includeHidden=true").path("categories"), "Restaurants")).isNotNull();

        JsonNode u = data(api.post(p + "/" + sys + "/unhide", null, a.admin()));
        assertThat(u.path("hidden").asBoolean(true)).isFalse();
        assertThat(find(tree(a.admin(), a.gid(), "").path("categories"), "Travel")).isNotNull();
        // unhiding something never hidden is fine and leaves no row behind
        String other = systemId("expense.health");
        assertThat(api.post(p + "/" + other + "/unhide", null, a.admin()).statusCode()).isEqualTo(200);
    }

    // ---- archive / restore ---------------------------------------------------------------------------------------------

    @Test
    void archiveHidesFromPickersButTheRowAndNameStayAndRestoreBringsItBack() throws Exception {
        Family f = family("archive");
        String p = cats(f.gid());
        String id = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();

        JsonNode a = data(api.post(p + "/" + id + "/archive", null, f.admin()));
        assertThat(a.path("archived").asBoolean()).isTrue();
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Pets")).isNull();
        assertThat(tree(f.admin(), f.gid(), "").path("counts").path("EXPENSE").asInt()).isEqualTo(15);
        JsonNode withArchived = tree(f.admin(), f.gid(), "?includeArchived=true");
        assertThat(find(withArchived.path("categories"), "Pets").path("archived").asBoolean()).isTrue();
        assertThat(withArchived.path("counts").path("EXPENSE").asInt()).isEqualTo(16);
        assertThat(api.text("select name from categories where id = ?::uuid", id)).isEqualTo("Pets"); // old data still resolves
        assertThat(api.post(p + "/" + id + "/archive", null, f.admin()).statusCode()).isEqualTo(200); // idempotent

        // editing an archived category is refused, the name can be reused meanwhile
        assertFailure(api.patch(p + "/" + id, body("name", "Pets 2"), f.admin()), 409);
        String second = api.createCategory(f.admin(), f.gid(), "pets", "EXPENSE", null).path("id").asText();
        assertFailure(api.post(p + "/" + id + "/restore", null, f.admin()), 409); // name taken now
        api.post(p + "/" + second + "/archive", null, f.admin());

        JsonNode r = data(api.post(p + "/" + id + "/restore", null, f.admin()));
        assertThat(r.path("archived").asBoolean(true)).isFalse();
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Pets")).isNotNull();
        assertThat(api.post(p + "/" + id + "/restore", null, f.admin()).statusCode()).isEqualTo(200); // idempotent
    }

    @Test
    void aParentWithActiveChildrenCannotBeArchivedUntilTheyAreArchivedOrMoved() {
        Family f = family("archivekids");
        String p = cats(f.gid());
        String parent = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String c1 = api.createCategory(f.admin(), f.gid(), "Dog", "EXPENSE", parent).path("id").asText();
        String c2 = api.createCategory(f.admin(), f.gid(), "Cat", "EXPENSE", parent).path("id").asText();

        var blocked = api.post(p + "/" + parent + "/archive", null, f.admin());
        assertFailure(blocked, 409);
        assertThat(message(blocked)).contains("sub-categories");
        api.post(p + "/" + c1 + "/archive", null, f.admin());
        assertFailure(api.post(p + "/" + parent + "/archive", null, f.admin()), 409); // c2 still active
        api.patch(p + "/" + c2, body("makeTopLevel", true), f.admin()); // moved away
        assertThat(api.post(p + "/" + parent + "/archive", null, f.admin()).statusCode()).isEqualTo(200);

        // a child cannot be restored while its parent is archived; no sub-category can be created under it
        assertFailure(api.post(p + "/" + c1 + "/restore", null, f.admin()), 409);
        assertFailure(api.post(p, body("name", "Fish", "type", "EXPENSE", "parentId", parent), f.admin()), 409);
        api.post(p + "/" + parent + "/restore", null, f.admin());
        assertThat(api.post(p + "/" + c1 + "/restore", null, f.admin()).statusCode()).isEqualTo(200);
    }

    @Test
    void systemCategoriesCannotBeArchivedRestoredOrDeletedOnlyHidden() {
        Family f = family("sysarch");
        String p = cats(f.gid());
        for (String key : List.of("expense.groceries", "expense.groceries.milk_dairy", "income.salary")) {
            String id = systemId(key);
            assertFailure(api.post(p + "/" + id + "/archive", null, f.admin()), 409);
            assertFailure(api.post(p + "/" + id + "/restore", null, f.admin()), 409);
            assertFailure(api.delete(p + "/" + id, f.admin()), 409);
        }
        assertThat(find(tree(f.admin(), f.gid(), "").path("categories"), "Groceries")).isNotNull();
    }

    // ---- in-use rules (real transaction / budget / plan rows) --------------------------------------------------------

    @Test
    void aCategoryUsedByATransactionCannotBeDeletedButCanBeArchivedAndStillResolves() throws Exception {
        Family f = family("inuse-txn");
        String p = cats(f.gid());
        String id = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String plan = api.insertPlan(f.gid(), null);
        api.insertTransaction(plan, id, f.admin().id());

        var del = api.delete(p + "/" + id, f.admin());
        assertFailure(del, 409);
        assertThat(message(del)).contains("Archive it instead");
        assertThat(api.scalar("select count(*) from categories where id = ?::uuid", id)).isEqualTo(1);

        assertThat(api.post(p + "/" + id + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.text("select c.name from transactions t join categories c on c.id = t.category_id where t.category_id = ?::uuid", id))
                .isEqualTo("Pets");
        assertFailure(api.delete(p + "/" + id, f.admin()), 409); // still used while archived
    }

    @Test
    void aCategoryUsedByABudgetAllocationOrAPlanCannotBeDeleted() throws Exception {
        Family f = family("inuse-budget");
        String p = cats(f.gid());
        String viaBudget = api.createCategory(f.admin(), f.gid(), "Budgeted", "EXPENSE", null).path("id").asText();
        String viaPlan = api.createCategory(f.admin(), f.gid(), "Planned", "EXPENSE", null).path("id").asText();
        String plan = api.insertPlan(f.gid(), viaPlan);
        api.insertBudgetAllocation(plan, viaBudget);

        assertFailure(api.delete(p + "/" + viaBudget, f.admin()), 409);
        assertFailure(api.delete(p + "/" + viaPlan, f.admin()), 409);
        assertThat(api.post(p + "/" + viaBudget + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.post(p + "/" + viaPlan + "/archive", null, f.admin()).statusCode()).isEqualTo(200);
    }

    @Test
    void anUnusedCategoryIsDeletedForGoodTogetherWithItsHiddenFlagAndIsThenA404() throws Exception {
        Family f = family("delete");
        String p = cats(f.gid());
        String id = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        api.post(p + "/" + id + "/hide", null, f.admin());
        assertThat(api.scalar("select count(*) from category_group_settings where category_id = ?::uuid", id)).isEqualTo(1);

        assertThat(api.delete(p + "/" + id, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.scalar("select count(*) from categories where id = ?::uuid", id)).isZero();
        assertThat(api.scalar("select count(*) from category_group_settings where category_id = ?::uuid", id)).isZero();
        assertFailure(api.delete(p + "/" + id, f.admin()), 404);
        assertFailure(api.post(p + "/" + id + "/archive", null, f.admin()), 404);
        // the name is free again; an archived unused category can be deleted too
        String again = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        api.post(p + "/" + again + "/archive", null, f.admin());
        assertThat(api.delete(p + "/" + again, f.admin()).statusCode()).isEqualTo(200);
    }

    @Test
    void aCategoryWithSubCategoriesCannotBeDeleted() {
        Family f = family("deletekids");
        String p = cats(f.gid());
        String parent = api.createCategory(f.admin(), f.gid(), "Pets", "EXPENSE", null).path("id").asText();
        String kid = api.createCategory(f.admin(), f.gid(), "Dog", "EXPENSE", parent).path("id").asText();
        assertFailure(api.delete(p + "/" + parent, f.admin()), 409);
        api.post(p + "/" + kid + "/archive", null, f.admin());
        assertFailure(api.delete(p + "/" + parent, f.admin()), 409); // archived children still block
        assertThat(api.delete(p + "/" + kid, f.admin()).statusCode()).isEqualTo(200);
        assertThat(api.delete(p + "/" + parent, f.admin()).statusCode()).isEqualTo(200);
    }

    // ---- misc ----------------------------------------------------------------------------------------------------------

    @Test
    void malformedIdsAre400AndUnknownIdsAre404() {
        Family f = family("ids");
        String p = cats(f.gid());
        assertFailure(api.get("/groups/not-a-uuid/categories", f.admin()), 400);
        assertFailure(api.patch(p + "/xyz", body("name", "A"), f.admin()), 400);
        assertFailure(api.post(p + "/xyz/hide", null, f.admin()), 400);
        String ghost = java.util.UUID.randomUUID().toString();
        assertFailure(api.patch(p + "/" + ghost, body("name", "A"), f.admin()), 404);
        assertFailure(api.post(p + "/" + ghost + "/hide", null, f.admin()), 404);
        assertFailure(api.post(p + "/" + ghost + "/archive", null, f.admin()), 404);
        assertFailure(api.post(p + "/" + ghost + "/restore", null, f.admin()), 404);
        assertFailure(api.delete(p + "/" + ghost, f.admin()), 404);
    }

    @Test
    void archivedGroupAnswers404ForCategories() {
        Family f = family("archgroup");
        assertThat(api.delete("/groups/" + f.gid(), f.admin()).statusCode()).isEqualTo(200);
        assertFailure(api.get(cats(f.gid()), f.admin()), 404);
        assertFailure(api.post(cats(f.gid()), body("name", "A", "type", "EXPENSE"), f.admin()), 404);
    }
}
