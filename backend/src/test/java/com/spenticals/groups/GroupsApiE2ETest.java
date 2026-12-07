package com.spenticals.groups;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.groups.GroupsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.hibernate.SessionFactory;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Groups API end to end: real app, real Postgres (scratch DB), every endpoint and rule of the Groups module. */
class GroupsApiE2ETest {

    private static GroupsApi api;

    @BeforeAll
    static void start() throws SQLException {
        api = GroupsApi.start();
    }

    @AfterAll
    static void stop() throws SQLException {
        if (api != null) {
            api.close();
        }
    }

    private static String id(JsonNode group) {
        return group.path("id").asText();
    }

    private static void assertFailure(HttpResponse<String> r, int status) {
        assertThat(r.statusCode()).as(r.body()).isEqualTo(status);
        JsonNode body = GroupsApi.json(r);
        assertThat(body.path("success").asBoolean(true)).isFalse();
        assertThat(body.path("message").asText()).isNotBlank();
        assertThat(body.path("data").isNull()).isTrue();
    }

    // ---- personal group ------------------------------------------------------------------------------------------

    @Test
    void registrationCreatesOnePersonalGroupWithTheUserAsAdminAndOwner() throws Exception {
        Person a = api.newPerson("reg");
        JsonNode list = GroupsApi.data(api.get("/groups", a));
        assertThat(list).hasSize(1);
        JsonNode personal = list.get(0);
        assertThat(personal.path("type").asText()).isEqualTo("PERSONAL");
        assertThat(personal.path("name").asText()).isEqualTo("Personal");
        assertThat(personal.path("myRole").asText()).isEqualTo("ADMIN");
        assertThat(personal.path("memberCount").asInt()).isEqualTo(1);
        assertThat(personal.path("ownerId").asText()).isEqualTo(a.id().toString());
        assertThat(api.scalar("select count(*) from groups where owner_id = ?::uuid and type = 'PERSONAL'", a.id().toString()))
                .isEqualTo(1);
        // the code of a personal group is never shown
        JsonNode detail = GroupsApi.data(api.get("/groups/" + id(personal), a));
        assertThat(detail.has("inviteCode")).isFalse();
        assertThat(detail.path("memberCount").asInt()).isEqualTo(1);
    }

    @Test
    void personalGroupCannotBeCreatedManuallyLeftDeletedJoinedRotatedOrChanged() throws Exception {
        Person a = api.newPerson("pers");
        assertFailure(api.post("/groups", Map.of("name", "Mine", "type", "PERSONAL"), a), 400);

        String pid = id(GroupsApi.data(api.get("/groups", a)).get(0));
        assertFailure(api.post("/groups/" + pid + "/leave", null, a), 409);
        assertFailure(api.delete("/groups/" + pid, a), 409);
        assertFailure(api.delete("/groups/" + pid + "/members/" + a.id(), a), 409);
        assertFailure(api.post("/groups/" + pid + "/invite/rotate", null, a), 409);
        assertFailure(api.patch("/groups/" + pid + "/members/" + a.id(), Map.of("role", "VIEWER"), a), 409);

        // its (internal) invite code cannot be used to join: same 404 as any unknown code
        String code = api.text("select invite_code from groups where id = ?::uuid", pid);
        Person b = api.newPerson("pers-b");
        assertFailure(api.post("/groups/join", Map.of("inviteCode", code), b), 404);
        assertThat(api.memberCount(pid)).isEqualTo(1);
        // it can be renamed by its owner
        assertThat(api.patch("/groups/" + pid, Map.of("name", "My money"), a).statusCode()).isEqualTo(200);
    }

    // ---- create / list / get -------------------------------------------------------------------------------------

    @Test
    void createFamilyGroupMakesCreatorAdminAndOwner() {
        Person a = api.newPerson("create");
        var r = api.post("/groups", Map.of("name", "  Home  ", "type", "FAMILY"), a);
        assertThat(r.statusCode()).isEqualTo(201);
        assertThat(GroupsApi.json(r).path("success").asBoolean()).isTrue();
        JsonNode g = GroupsApi.data(r);
        assertThat(g.path("name").asText()).isEqualTo("Home");
        assertThat(g.path("type").asText()).isEqualTo("FAMILY");
        assertThat(g.path("myRole").asText()).isEqualTo("ADMIN");
        assertThat(g.path("memberCount").asInt()).isEqualTo(1);
        assertThat(g.path("ownerId").asText()).isEqualTo(a.id().toString());
        assertThat(g.path("inviteCode").asText()).matches("[ABCDEFGHJKMNPQRSTUVWXYZ23456789]{12}");
        assertThat(api.createGroup(a, "Biz", "BUSINESS").path("type").asText()).isEqualTo("BUSINESS");
    }

    @Test
    void createValidatesNameAndType() {
        Person a = api.newPerson("val");
        assertFailure(api.post("/groups", Map.of("name", "", "type", "FAMILY"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "   ", "type", "FAMILY"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "a".repeat(101), "type", "FAMILY"), a), 400);
        assertThat(api.post("/groups", Map.of("name", "a".repeat(100), "type", "FAMILY"), a).statusCode()).isEqualTo(201);
        assertFailure(api.post("/groups", Map.of("name", "bad\u0000name", "type", "FAMILY"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "two\nlines", "type", "FAMILY"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "न".repeat(150), "type", "FAMILY"), a), 400); // > 400 UTF-8 bytes
        assertFailure(api.post("/groups", Map.of("name", "​​", "type", "FAMILY"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "ok"), a), 400);
        assertFailure(api.post("/groups", Map.of("name", "ok", "type", "SPACESHIP"), a), 400);
        assertFailure(api.post("/groups", "{not json", a), 400);
        // Devanagari within the limits is fine
        assertThat(api.post("/groups", Map.of("name", "परिवार", "type", "FAMILY"), a).statusCode())
                .isEqualTo(201);
    }

    @Test
    void listShowsMyActiveGroupsWithRoleAndMemberCountAndNothingElse() {
        Person a = api.newPerson("list-a");
        Person b = api.newPerson("list-b");
        JsonNode family = api.createGroup(a, "Zeta family", "FAMILY");
        api.createGroup(a, "Alpha biz", "BUSINESS");
        api.createGroup(b, "Other", "FAMILY");
        api.addMember(a, family, b, "EDITOR");

        JsonNode listA = GroupsApi.data(api.get("/groups", a));
        List<String> names = new ArrayList<>();
        listA.forEach(g -> names.add(g.path("name").asText()));
        assertThat(names).containsExactly("Personal", "Zeta family", "Alpha biz"); // personal first, then type, then name
        assertThat(listA.get(1).path("memberCount").asInt()).isEqualTo(2);
        assertThat(listA.get(1).path("myRole").asText()).isEqualTo("ADMIN");
        assertThat(listA.get(1).has("inviteCode")).isFalse(); // the list never carries invite codes

        JsonNode listB = GroupsApi.data(api.get("/groups", b));
        assertThat(listB).hasSize(3);
        listB.forEach(g -> {
            if (g.path("name").asText().equals("Zeta family")) {
                assertThat(g.path("myRole").asText()).isEqualTo("EDITOR");
            }
        });
    }

    @Test
    void listUsesTheSameNumberOfStatementsForOneGroupAndForMany() {
        SessionFactory sf = api.ctx.getBean(jakarta.persistence.EntityManagerFactory.class).unwrap(SessionFactory.class);
        Person few = api.newPerson("n1-few");
        Person many = api.newPerson("n1-many");
        for (int i = 0; i < 8; i++) {
            api.createGroup(many, "G" + i, i % 2 == 0 ? "FAMILY" : "BUSINESS");
        }
        api.get("/groups", few); // warm up
        sf.getStatistics().clear();
        assertThat(api.get("/groups", few).statusCode()).isEqualTo(200);
        long statementsForOne = sf.getStatistics().getPrepareStatementCount();
        sf.getStatistics().clear();
        var r = api.get("/groups", many);
        assertThat(GroupsApi.data(r)).hasSize(9);
        assertThat(sf.getStatistics().getPrepareStatementCount()).isEqualTo(statementsForOne);
    }

    @Test
    void getReturnsDetailAndTheInviteCodeOnlyToAnAdmin() {
        Person a = api.newPerson("get-a");
        Person b = api.newPerson("get-b");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        api.addMember(a, g, b, null);

        JsonNode asAdmin = GroupsApi.data(api.get("/groups/" + id(g), a));
        assertThat(asAdmin.path("inviteCode").asText()).isEqualTo(g.path("inviteCode").asText());
        assertThat(asAdmin.path("memberCount").asInt()).isEqualTo(2);
        JsonNode asViewer = GroupsApi.data(api.get("/groups/" + id(g), b));
        assertThat(asViewer.path("myRole").asText()).isEqualTo("VIEWER");
        assertThat(asViewer.has("inviteCode")).isFalse();
        assertThat(asViewer.path("ownerId").asText()).isEqualTo(a.id().toString());
    }

    @Test
    void unauthenticatedAndMalformedRequests() {
        assertThat(api.call("GET", "/groups", null, null).statusCode()).isEqualTo(401);
        assertThat(api.call("POST", "/groups/join", Map.of("inviteCode", "ABCDEFGHJKMN"), null).statusCode()).isEqualTo(401);
        Person a = api.newPerson("mal");
        assertFailure(api.get("/groups/not-a-uuid", a), 400);
        assertFailure(api.get("/groups/" + UUID.randomUUID(), a), 404);
    }

    @Test
    void tokenOfADeactivatedUserIsRefused() throws Exception {
        Person a = api.newPerson("inactive");
        api.exec("update users set status = 'INACTIVE'::user_status where id = ?::uuid", a.id().toString());
        assertThat(api.get("/groups", a).statusCode()).isEqualTo(401);
    }

    // ---- update --------------------------------------------------------------------------------------------------

    @Test
    void adminRenamesAndSetsSettingsOthersCannot() throws Exception {
        Person a = api.newPerson("upd-a");
        Person b = api.newPerson("upd-b");
        JsonNode g = api.createGroup(a, "Old", "FAMILY");
        api.addMember(a, g, b, "EDITOR");

        var r = api.patch("/groups/" + id(g), Map.of("name", "  New name ", "settings", Map.of("currency", "INR")), a);
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(GroupsApi.data(r).path("name").asText()).isEqualTo("New name");
        assertThat(GroupsApi.data(r).path("settings").path("currency").asText()).isEqualTo("INR");
        assertThat(GroupsApi.data(api.get("/groups/" + id(g), b)).path("settings").path("currency").asText()).isEqualTo("INR");
        // name only leaves the settings alone
        assertThat(GroupsApi.data(api.patch("/groups/" + id(g), Map.of("name", "Third"), a)).path("settings").path("currency")
                .asText()).isEqualTo("INR");

        assertFailure(api.patch("/groups/" + id(g), Map.of("name", "Hacked"), b), 403); // EDITOR is not enough
        assertFailure(api.patch("/groups/" + id(g), Map.of(), a), 400); // nothing to update
        assertFailure(api.patch("/groups/" + id(g), Map.of("name", " "), a), 400);
        assertFailure(api.patch("/groups/" + id(g), Map.of("settings", Map.of("blob", "x".repeat(5000))), a), 400);
        assertThat(api.text("select name from groups where id = ?::uuid", id(g))).isEqualTo("Third");
    }

    // ---- join ----------------------------------------------------------------------------------------------------

    @Test
    void joinByCodeMakesAViewerAndIsIdempotent() throws Exception {
        Person a = api.newPerson("join-a");
        Person b = api.newPerson("join-b");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String code = g.path("inviteCode").asText();

        var first = api.post("/groups/join", Map.of("inviteCode", code), b);
        assertThat(first.statusCode()).isEqualTo(201);
        assertThat(GroupsApi.data(first).path("myRole").asText()).isEqualTo("VIEWER");
        assertThat(GroupsApi.data(first).path("memberCount").asInt()).isEqualTo(2);
        assertThat(GroupsApi.data(first).has("inviteCode")).isFalse();

        // joining again: 200, same group, nothing changes, even after the admin promoted the user
        api.patch("/groups/" + id(g) + "/members/" + b.id(), Map.of("role", "EDITOR"), a);
        var second = api.post("/groups/join", Map.of("inviteCode", code), b);
        assertThat(second.statusCode()).isEqualTo(200);
        assertThat(GroupsApi.data(second).path("myRole").asText()).isEqualTo("EDITOR");
        assertThat(api.memberCount(id(g))).isEqualTo(2);

        // the owner "joining" their own group is the same idempotent 200 and keeps ADMIN
        var own = api.post("/groups/join", Map.of("inviteCode", code), a);
        assertThat(own.statusCode()).isEqualTo(200);
        assertThat(GroupsApi.data(own).path("myRole").asText()).isEqualTo("ADMIN");
    }

    @Test
    void joinAcceptsLowerCaseAndWhitespaceAndRejectsBadCodesWithOne404() {
        Person a = api.newPerson("jc-a");
        Person b = api.newPerson("jc-b");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String code = g.path("inviteCode").asText();

        HttpResponse<String> unknown = api.post("/groups/join", Map.of("inviteCode", "ABCDEFGHJKMN"), b);
        assertFailure(unknown, 404);
        for (String bad : new String[] {"short", "x".repeat(40), "ABC-DEF-GHI!", "0O1IL0O1IL01"}) {
            HttpResponse<String> r = api.post("/groups/join", Map.of("inviteCode", bad), b);
            assertFailure(r, 404);
            assertThat(GroupsApi.json(r).path("message").asText()).isEqualTo(GroupsApi.json(unknown).path("message").asText());
        }
        assertFailure(api.post("/groups/join", Map.of("inviteCode", ""), b), 400);
        assertFailure(api.post("/groups/join", Map.of("inviteCode", "x".repeat(65)), b), 400);
        assertFailure(api.post("/groups/join", Map.of(), b), 400);

        assertThat(api.post("/groups/join", Map.of("inviteCode", "  " + code.toLowerCase() + " "), b).statusCode()).isEqualTo(201);
    }

    @Test
    void rotateInvalidatesTheOldCodeAndOnlyAnAdminCanRotate() throws Exception {
        Person a = api.newPerson("rot-a");
        Person b = api.newPerson("rot-b");
        Person c = api.newPerson("rot-c");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String oldCode = g.path("inviteCode").asText();
        api.addMember(a, g, b, "EDITOR");

        assertFailure(api.post("/groups/" + id(g) + "/invite/rotate", null, b), 403);
        var r = api.post("/groups/" + id(g) + "/invite/rotate", null, a);
        assertThat(r.statusCode()).isEqualTo(200);
        String newCode = GroupsApi.data(r).path("inviteCode").asText();
        assertThat(newCode).isNotEqualTo(oldCode).matches("[A-Z0-9]{12}");
        assertThat(GroupsApi.data(r).path("rotatedAt").asText()).isNotBlank();
        assertThat(api.text("select invite_code_rotated_at is not null from groups where id = ?::uuid", id(g))).isEqualTo("t");

        assertFailure(api.post("/groups/join", Map.of("inviteCode", oldCode), c), 404);
        assertThat(api.post("/groups/join", Map.of("inviteCode", newCode), c).statusCode()).isEqualTo(201);
        assertThat(GroupsApi.data(api.get("/groups/" + id(g), a)).path("inviteCode").asText()).isEqualTo(newCode);
    }

    // ---- members -------------------------------------------------------------------------------------------------

    @Test
    void membersListShowsNamesAndEmailsOnlyToAdmins() {
        Person a = api.newPerson("ml-a");
        Person b = api.newPerson("ml-b");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        api.addMember(a, g, b, null);

        JsonNode asAdmin = GroupsApi.data(api.get("/groups/" + id(g) + "/members", a));
        assertThat(asAdmin).hasSize(2);
        assertThat(asAdmin.get(0).path("userId").asText()).isEqualTo(a.id().toString()); // oldest first
        assertThat(asAdmin.get(0).path("role").asText()).isEqualTo("ADMIN");
        assertThat(asAdmin.get(0).path("displayName").asText()).isEqualTo("Person ml-a");
        assertThat(asAdmin.get(1).path("email").asText()).isEqualTo(b.email());

        var asViewerResponse = api.get("/groups/" + id(g) + "/members", b);
        assertThat(asViewerResponse.statusCode()).isEqualTo(200);
        JsonNode asViewer = GroupsApi.data(asViewerResponse);
        assertThat(asViewer).hasSize(2);
        asViewer.forEach(m -> {
            assertThat(m.has("email")).isFalse();
            assertThat(m.path("displayName").asText()).isNotBlank();
        });
        assertThat(asViewerResponse.body()).doesNotContain(a.email()).doesNotContain(b.email());
        assertThat(asViewerResponse.body()).doesNotContain("passwordHash").doesNotContain("password_hash");
    }

    @Test
    void roleMatrixViewerEditorAdmin() throws Exception {
        Person admin = api.newPerson("rm-admin");
        Person editor = api.newPerson("rm-editor");
        Person viewer = api.newPerson("rm-viewer");
        JsonNode g = api.createGroup(admin, "Home", "FAMILY");
        String gid = id(g);
        api.addMember(admin, g, editor, "EDITOR");
        api.addMember(admin, g, viewer, null);

        for (Person p : List.of(editor, viewer)) { // not admins: every management call is 403
            assertFailure(api.patch("/groups/" + gid, Map.of("name", "x"), p), 403);
            assertFailure(api.delete("/groups/" + gid, p), 403);
            assertFailure(api.post("/groups/" + gid + "/invite/rotate", null, p), 403);
            assertFailure(api.patch("/groups/" + gid + "/members/" + viewer.id(), Map.of("role", "ADMIN"), p), 403);
            assertFailure(api.delete("/groups/" + gid + "/members/" + admin.id(), p), 403);
            assertThat(api.get("/groups/" + gid, p).statusCode()).isEqualTo(200); // reads are fine
            assertThat(api.get("/groups/" + gid + "/members", p).statusCode()).isEqualTo(200);
        }
        assertThat(api.memberCount(gid)).isEqualTo(3);
        assertThat(api.text("select name from groups where id = ?::uuid", gid)).isEqualTo("Home");
    }

    @Test
    void changeRoleRulesAndLastAdminGuard() throws Exception {
        Person a = api.newPerson("cr-a");
        Person b = api.newPerson("cr-b");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String gid = id(g);
        api.addMember(a, g, b, null);

        assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "OWNER"), a), 400);
        assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", ""), a), 400);
        assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of(), a), 400);
        assertFailure(api.patch("/groups/" + gid + "/members/" + UUID.randomUUID(), Map.of("role", "EDITOR"), a), 404);

        // the only admin cannot be demoted (not even by themselves): 409 with a clear message
        var last = api.patch("/groups/" + gid + "/members/" + a.id(), Map.of("role", "EDITOR"), a);
        assertFailure(last, 409);
        assertThat(GroupsApi.json(last).path("message").asText()).contains("at least one admin");
        assertThat(api.adminCount(gid)).isEqualTo(1);

        // promote B (case-insensitive role), then A can step down
        var promote = api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "admin"), a);
        assertThat(promote.statusCode()).isEqualTo(200);
        assertThat(GroupsApi.data(promote).path("role").asText()).isEqualTo("ADMIN");
        assertThat(api.patch("/groups/" + gid + "/members/" + a.id(), Map.of("role", "VIEWER"), a).statusCode()).isEqualTo(200);
        assertThat(api.adminCount(gid)).isEqualTo(1);
        // A is a VIEWER now and lost the management rights; B is the last admin and cannot be demoted by B
        assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "VIEWER"), a), 403);
        assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "VIEWER"), b), 409);
        // same role again is a harmless no-op
        assertThat(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "ADMIN"), b).statusCode()).isEqualTo(200);
    }

    @Test
    void removeAndLeaveRules() throws Exception {
        Person a = api.newPerson("rl-a");
        Person b = api.newPerson("rl-b");
        Person c = api.newPerson("rl-c");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String gid = id(g);
        api.addMember(a, g, b, null);
        api.addMember(a, g, c, "EDITOR");

        // the last admin cannot leave or be removed
        assertFailure(api.post("/groups/" + gid + "/leave", null, a), 409);
        assertFailure(api.delete("/groups/" + gid + "/members/" + a.id(), a), 409);
        assertThat(api.adminCount(gid)).isEqualTo(1);

        // admin removes a member; the removed user no longer sees the group at all
        assertThat(api.delete("/groups/" + gid + "/members/" + b.id(), a).statusCode()).isEqualTo(200);
        assertFailure(api.get("/groups/" + gid, b), 404);
        assertThat(GroupsApi.data(api.get("/groups", b))).hasSize(1); // only the personal group
        assertFailure(api.delete("/groups/" + gid + "/members/" + b.id(), a), 404); // already gone

        // a non-admin member may leave (the leave path), also through DELETE on themselves
        assertThat(api.post("/groups/" + gid + "/leave", null, c).statusCode()).isEqualTo(200);
        assertFailure(api.get("/groups/" + gid, c), 404);
        assertThat(api.memberCount(gid)).isEqualTo(1);

        // with a second admin the first one can leave (the admin removing themselves)
        api.addMember(a, g, b, "ADMIN");
        assertThat(api.delete("/groups/" + gid + "/members/" + a.id(), a).statusCode()).isEqualTo(200);
        assertThat(api.adminCount(gid)).isEqualTo(1);
        // and now B, the last admin, is stuck with the guard
        assertFailure(api.post("/groups/" + gid + "/leave", null, b), 409);

        // can rejoin by code after leaving
        assertThat(api.post("/groups/join", Map.of("inviteCode", g.path("inviteCode").asText()), c).statusCode()).isEqualTo(201);
    }

    // ---- delete (soft) -------------------------------------------------------------------------------------------

    @Test
    void deleteArchivesTheGroupEvenForTheLastAdmin() throws Exception {
        Person a = api.newPerson("del-a");
        Person b = api.newPerson("del-b");
        Person outsider = api.newPerson("del-c");
        JsonNode g = api.createGroup(a, "Home", "FAMILY");
        String gid = id(g);
        String code = g.path("inviteCode").asText();
        api.addMember(a, g, b, "EDITOR");

        assertFailure(api.delete("/groups/" + gid, b), 403);
        var r = api.delete("/groups/" + gid, a);
        assertThat(r.statusCode()).isEqualTo(200);
        assertThat(GroupsApi.json(r).path("success").asBoolean()).isTrue();

        assertThat(api.text("select deleted_at is not null from groups where id = ?::uuid", gid)).isEqualTo("t"); // soft
        assertThat(api.memberCount(gid)).isEqualTo(2); // rows are kept

        for (Person p : List.of(a, b)) { // archived: gone for everybody, including the former admin
            assertFailure(api.get("/groups/" + gid, p), 404);
            assertFailure(api.patch("/groups/" + gid, Map.of("name", "x"), p), 404);
            assertFailure(api.delete("/groups/" + gid, p), 404);
            assertFailure(api.get("/groups/" + gid + "/members", p), 404);
            assertFailure(api.post("/groups/" + gid + "/invite/rotate", null, p), 404);
            assertFailure(api.post("/groups/" + gid + "/leave", null, p), 404);
            assertFailure(api.delete("/groups/" + gid + "/members/" + a.id(), p), 404);
            assertFailure(api.patch("/groups/" + gid + "/members/" + b.id(), Map.of("role", "VIEWER"), p), 404);
            JsonNode list = GroupsApi.data(api.get("/groups", p));
            assertThat(list).hasSize(1); // only the personal group is left
            assertThat(list.get(0).path("type").asText()).isEqualTo("PERSONAL");
        }
        assertFailure(api.post("/groups/join", Map.of("inviteCode", code), outsider), 404);
    }

    // ---- join rate limit -----------------------------------------------------------------------------------------

    @Test
    void joinIsRateLimitedPerUserAndPerIp() throws Exception {
        try (GroupsApi limited = GroupsApi.start(
                "--spenticals.security.group-join-throttle.max-attempts-per-user=3",
                "--spenticals.security.group-join-throttle.max-attempts-per-ip=6")) {
            Person u1 = limited.newPerson("rate1");
            Person u2 = limited.newPerson("rate2");
            Map<String, String> wrong = Map.of("inviteCode", "ABCDEFGHJKMN");
            for (int i = 0; i < 3; i++) {
                assertThat(limited.post("/groups/join", wrong, u1).statusCode()).isEqualTo(404);
            }
            var blocked = limited.post("/groups/join", wrong, u1);
            assertFailure(blocked, 429);
            assertThat(Long.parseLong(blocked.headers().firstValue("Retry-After").orElseThrow())).isPositive();
            // a correct code is refused too while blocked (the limit counts every attempt)
            JsonNode g = limited.createGroup(u2, "Home", "FAMILY");
            assertFailure(limited.post("/groups/join", Map.of("inviteCode", g.path("inviteCode").asText()), u1), 429);

            // the second user is only limited by the IP counter (all calls come from 127.0.0.1): 5 attempts used so far
            assertThat(limited.post("/groups/join", wrong, u2).statusCode()).isEqualTo(404); // IP attempt 6 of 6
            assertFailure(limited.post("/groups/join", wrong, u2), 429);
        }
    }

    // ---- registration is atomic with the personal group ----------------------------------------------------------

    @Test
    void everyRegisteredUserHasExactlyOnePersonalGroupInTheDatabase() throws Exception {
        Person a = api.newPerson("atomic-1");
        Person b = api.newPerson("atomic-2");
        assertThat(api.scalar("select count(*) from users u where not exists (select 1 from groups g join group_members m "
                + "on m.group_id = g.id where g.owner_id = u.id and g.type = 'PERSONAL' and m.user_id = u.id and m.role = 'ADMIN')"))
                .isZero();
        assertThat(api.scalar("select count(*) from groups where type = 'PERSONAL' and owner_id in (?::uuid, ?::uuid)",
                a.id().toString(), b.id().toString())).isEqualTo(2);
    }
}
