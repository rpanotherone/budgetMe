package com.spenticals.groups;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.groups.GroupsApi.Person;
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
 * Tenant isolation. User B has no relation to user A's groups. Every group endpoint must answer B with the SAME 404 it
 * gives for a group id that never existed (so B cannot even learn that the group exists), and must change nothing.
 */
class GroupsCrossTenantE2ETest {

    private static GroupsApi api;
    private static Person a;
    private static Person b;
    private static Person c; // member (VIEWER) of A's group
    private static JsonNode groupA;
    private static String gid;
    private static String personalOfA;

    @BeforeAll
    static void start() throws SQLException {
        api = GroupsApi.start();
        a = api.newPerson("tenant-a");
        b = api.newPerson("tenant-b");
        c = api.newPerson("tenant-c");
        groupA = api.createGroup(a, "A family", "FAMILY");
        gid = groupA.path("id").asText();
        api.addMember(a, groupA, c, null);
        personalOfA = GroupsApi.data(api.get("/groups", a)).get(0).path("id").asText();
    }

    @AfterAll
    static void stop() throws SQLException {
        if (api != null) {
            api.close();
        }
    }

    /** Every request B could try against group {@code g}, as {name, request-builder} pairs. */
    private static Map<String, Function<String, HttpResponse<String>>> attacks(Person caller) {
        Map<String, Function<String, HttpResponse<String>>> m = new LinkedHashMap<>();
        m.put("read", g -> api.get("/groups/" + g, caller));
        m.put("rename", g -> api.patch("/groups/" + g, Map.of("name", "pwned"), caller));
        m.put("settings", g -> api.patch("/groups/" + g, Map.of("settings", Map.of("x", 1)), caller));
        m.put("delete", g -> api.delete("/groups/" + g, caller));
        m.put("list members", g -> api.get("/groups/" + g + "/members", caller));
        m.put("rotate invite", g -> api.post("/groups/" + g + "/invite/rotate", null, caller));
        m.put("change role of A", g -> api.patch("/groups/" + g + "/members/" + a.id(), Map.of("role", "VIEWER"), caller));
        m.put("change own role", g -> api.patch("/groups/" + g + "/members/" + caller.id(), Map.of("role", "ADMIN"), caller));
        m.put("change role of C", g -> api.patch("/groups/" + g + "/members/" + c.id(), Map.of("role", "ADMIN"), caller));
        m.put("remove A", g -> api.delete("/groups/" + g + "/members/" + a.id(), caller));
        m.put("remove C", g -> api.delete("/groups/" + g + "/members/" + c.id(), caller));
        m.put("remove self", g -> api.delete("/groups/" + g + "/members/" + caller.id(), caller));
        m.put("leave", g -> api.post("/groups/" + g + "/leave", null, caller));
        return m;
    }

    @Test
    void outsiderGetsTheSame404AsForAGroupThatDoesNotExistOnEveryEndpoint() {
        String ghost = UUID.randomUUID().toString();
        Map<String, Function<String, HttpResponse<String>>> attacks = attacks(b);
        for (var attack : attacks.entrySet()) {
            HttpResponse<String> real = attack.getValue().apply(gid);
            HttpResponse<String> none = attack.getValue().apply(ghost);
            assertThat(real.statusCode()).as(attack.getKey() + " on A's group: " + real.body()).isEqualTo(404);
            assertThat(none.statusCode()).as(attack.getKey() + " on a missing group").isEqualTo(404);
            // indistinguishable: same message, same body shape, nothing about the group in the answer
            assertThat(real.body()).as(attack.getKey()).isEqualTo(none.body());
            assertThat(real.body()).doesNotContain("A family").doesNotContain(a.email()).doesNotContain(gid);
        }
    }

    @Test
    void outsiderCannotTouchTheOwnersPersonalGroupEither() {
        for (var attack : attacks(b).entrySet()) {
            HttpResponse<String> r = attack.getValue().apply(personalOfA);
            assertThat(r.statusCode()).as(attack.getKey() + ": " + r.body()).isEqualTo(404);
        }
    }

    @Test
    void outsiderListingNeverContainsOtherPeoplesGroups() {
        JsonNode list = GroupsApi.data(api.get("/groups", b));
        assertThat(list).hasSize(1); // B's own personal group only
        assertThat(list.get(0).path("ownerId").asText()).isEqualTo(b.id().toString());
        assertThat(api.get("/groups", b).body()).doesNotContain(gid).doesNotContain(personalOfA);
    }

    @Test
    void membershipOfAnotherGroupGivesNoAccess() {
        // B owns a group of their own and is ADMIN there; that must not open A's group
        JsonNode groupB = api.createGroup(b, "B business", "BUSINESS");
        for (var attack : attacks(b).entrySet()) {
            assertThat(attack.getValue().apply(gid).statusCode()).as(attack.getKey()).isEqualTo(404);
        }
        // B's own group works for B and is invisible to A
        assertThat(api.get("/groups/" + groupB.path("id").asText(), b).statusCode()).isEqualTo(200);
        assertThat(api.get("/groups/" + groupB.path("id").asText(), a).statusCode()).isEqualTo(404);
        assertThat(api.get("/groups/" + groupB.path("id").asText() + "/members", a).statusCode()).isEqualTo(404);
    }

    @Test
    void aMemberOfOneGroupCannotUseItsRoleInAnother() {
        // C is a VIEWER in A's group and ADMIN of its own; admin rights do not travel
        JsonNode groupC = api.createGroup(c, "C own", "FAMILY");
        assertThat(api.patch("/groups/" + groupC.path("id").asText(), Map.of("name", "C renamed"), c).statusCode()).isEqualTo(200);
        assertThat(api.patch("/groups/" + gid, Map.of("name", "C renamed"), c).statusCode()).isEqualTo(403); // member, too low
        // C cannot reach into the third group of B either
        JsonNode groupB = api.createGroup(b, "B family", "FAMILY");
        assertThat(api.get("/groups/" + groupB.path("id").asText(), c).statusCode()).isEqualTo(404);
        assertThat(api.delete("/groups/" + groupB.path("id").asText(), c).statusCode()).isEqualTo(404);
    }

    @Test
    void nothingChangedAfterTheAttacks() throws Exception {
        attacks(b).values().forEach(attack -> attack.apply(gid));
        attacks(b).values().forEach(attack -> attack.apply(personalOfA));

        JsonNode g = GroupsApi.data(api.get("/groups/" + gid, a));
        assertThat(g.path("name").asText()).isEqualTo("A family");
        assertThat(g.path("inviteCode").asText()).isEqualTo(groupA.path("inviteCode").asText());
        assertThat(g.has("settings") && !g.path("settings").isNull()).isFalse();
        assertThat(g.path("memberCount").asInt()).isEqualTo(2);
        assertThat(api.adminCount(gid)).isEqualTo(1);
        assertThat(api.scalar("select count(*) from group_members where group_id = ?::uuid and user_id = ?::uuid and role = 'ADMIN'",
                gid, a.id().toString())).isEqualTo(1);
        assertThat(api.scalar("select count(*) from group_members where group_id = ?::uuid and user_id = ?::uuid and role = 'VIEWER'",
                gid, c.id().toString())).isEqualTo(1);
        assertThat(api.text("select deleted_at::text from groups where id = ?::uuid", gid)).isNull();
        assertThat(api.scalar("select count(*) from group_members where user_id = ?::uuid and group_id in (?::uuid, ?::uuid)",
                b.id().toString(), gid, personalOfA)).isZero();
    }

    @Test
    void joiningWithTheCodeIsTheOnlyWayInAndThenAccessIsRoleBased() {
        Person d = api.newPerson("tenant-d");
        assertThat(api.get("/groups/" + gid, d).statusCode()).isEqualTo(404);
        assertThat(api.post("/groups/join", Map.of("inviteCode", groupA.path("inviteCode").asText()), d).statusCode())
                .isEqualTo(201);
        assertThat(api.get("/groups/" + gid, d).statusCode()).isEqualTo(200);
        assertThat(api.patch("/groups/" + gid, Map.of("name", "x"), d).statusCode()).isEqualTo(403); // VIEWER
        // after being removed D is an outsider again
        assertThat(api.delete("/groups/" + gid + "/members/" + d.id(), a).statusCode()).isEqualTo(200);
        assertThat(api.get("/groups/" + gid, d).statusCode()).isEqualTo(404);
    }

    @Test
    void archivedGroupIsInvisibleToItsFormerAdminAndToEveryoneElse() {
        Person x = api.newPerson("tenant-x");
        JsonNode gx = api.createGroup(x, "To archive", "FAMILY");
        String id = gx.path("id").asText();
        assertThat(api.delete("/groups/" + id, x).statusCode()).isEqualTo(200);
        String ghost = UUID.randomUUID().toString();
        for (var attack : attacks(x).entrySet()) {
            HttpResponse<String> r = attack.getValue().apply(id);
            assertThat(r.statusCode()).as(attack.getKey()).isEqualTo(404);
            assertThat(r.body()).as(attack.getKey()).isEqualTo(attack.getValue().apply(ghost).body());
        }
    }
}
