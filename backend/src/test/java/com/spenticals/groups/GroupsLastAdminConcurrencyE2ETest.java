package com.spenticals.groups;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.groups.GroupsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.function.Supplier;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/**
 * The last-admin guard under concurrency: admins acting at the same instant can never leave an active group without an
 * ADMIN. The service locks the group row (SELECT ... FOR UPDATE) before counting admins, so the second request waits
 * and then sees the first one's result.
 */
class GroupsLastAdminConcurrencyE2ETest {

    private static final int ROUNDS = 12;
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

    /** Runs all tasks at the same moment (barrier) and returns their HTTP status codes. */
    private static List<Integer> race(List<Supplier<HttpResponse<String>>> requests) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(requests.size());
        try {
            CountDownLatch ready = new CountDownLatch(requests.size());
            CountDownLatch go = new CountDownLatch(1);
            List<Future<Integer>> futures = new ArrayList<>();
            for (Supplier<HttpResponse<String>> request : requests) {
                Callable<Integer> task = () -> {
                    ready.countDown();
                    go.await();
                    return request.get().statusCode();
                };
                futures.add(pool.submit(task));
            }
            ready.await();
            go.countDown();
            List<Integer> codes = new ArrayList<>();
            for (Future<Integer> f : futures) {
                codes.add(f.get());
            }
            return codes;
        } finally {
            pool.shutdownNow();
        }
    }

    /** A FAMILY group with the given number of admins (the creator plus promoted joiners). */
    private static Object[] groupWithAdmins(int admins) {
        Person owner = api.newPerson("race-owner");
        JsonNode g = api.createGroup(owner, "Race", "FAMILY");
        Person[] people = new Person[admins];
        people[0] = owner;
        for (int i = 1; i < admins; i++) {
            people[i] = api.newPerson("race-admin" + i);
            api.addMember(owner, g, people[i], "ADMIN");
        }
        return new Object[] {g.path("id").asText(), people};
    }

    @Test
    void twoAdminsDemotingEachOtherAtOnceLeaveExactlyOneAdmin() throws Exception {
        for (int round = 0; round < ROUNDS; round++) {
            Object[] fixture = groupWithAdmins(2);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.patch("/groups/" + gid + "/members/" + p[1].id(), Map.of("role", "VIEWER"), p[0]),
                    () -> api.patch("/groups/" + gid + "/members/" + p[0].id(), Map.of("role", "VIEWER"), p[1])));
            // one demotion wins (200); the other either is refused as the last admin (409) or no longer has the
            // rights because it was demoted first (403). Either way exactly one admin is left.
            assertThat(codes).as("round " + round).contains(200).noneMatch(c -> c >= 500);
            assertThat(codes.stream().filter(c -> c == 200).count()).as("round " + round + " " + codes).isEqualTo(1);
            assertThat(api.adminCount(gid)).as("round " + round).isEqualTo(1);
        }
    }

    @Test
    void twoAdminsLeavingAtOnceLeaveExactlyOneAdmin() throws Exception {
        for (int round = 0; round < ROUNDS; round++) {
            Object[] fixture = groupWithAdmins(2);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.post("/groups/" + gid + "/leave", null, p[0]),
                    () -> api.post("/groups/" + gid + "/leave", null, p[1])));
            assertThat(codes).as("round " + round).containsExactlyInAnyOrder(200, 409);
            assertThat(api.adminCount(gid)).as("round " + round).isEqualTo(1);
            assertThat(api.memberCount(gid)).isEqualTo(1);
        }
    }

    @Test
    void twoAdminsRemovingEachOtherAtOnceLeaveExactlyOneAdmin() throws Exception {
        for (int round = 0; round < ROUNDS; round++) {
            Object[] fixture = groupWithAdmins(2);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.delete("/groups/" + gid + "/members/" + p[1].id(), p[0]),
                    () -> api.delete("/groups/" + gid + "/members/" + p[0].id(), p[1])));
            // the loser is either refused as the last admin or is already out of the group (404)
            assertThat(codes.stream().filter(c -> c == 200).count()).as("round " + round + " " + codes).isEqualTo(1);
            assertThat(codes).noneMatch(c -> c >= 500);
            assertThat(api.adminCount(gid)).as("round " + round).isEqualTo(1);
            assertThat(api.memberCount(gid)).isEqualTo(1);
        }
    }

    @Test
    void threeAdminsAllLeavingAtOnceTwoSucceedOneIsRefused() throws Exception {
        for (int round = 0; round < ROUNDS / 2; round++) {
            Object[] fixture = groupWithAdmins(3);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.post("/groups/" + gid + "/leave", null, p[0]),
                    () -> api.post("/groups/" + gid + "/leave", null, p[1]),
                    () -> api.post("/groups/" + gid + "/leave", null, p[2])));
            assertThat(codes).as("round " + round).containsExactlyInAnyOrder(200, 200, 409);
            assertThat(api.adminCount(gid)).as("round " + round).isEqualTo(1);
        }
    }

    @Test
    void demotingTheOtherAdminWhileTheOtherLeavesNeverEndsWithoutAdmin() throws Exception {
        for (int round = 0; round < ROUNDS; round++) {
            Object[] fixture = groupWithAdmins(2);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.patch("/groups/" + gid + "/members/" + p[1].id(), Map.of("role", "EDITOR"), p[0]),
                    () -> api.post("/groups/" + gid + "/leave", null, p[1])));
            assertThat(codes).noneMatch(c -> c >= 500);
            assertThat(api.adminCount(gid)).as("round " + round + " " + codes).isGreaterThanOrEqualTo(1);
        }
    }

    @Test
    void deletingTheGroupWhileAdminsChangeRolesNeverFails() throws Exception {
        for (int round = 0; round < ROUNDS / 2; round++) {
            Object[] fixture = groupWithAdmins(2);
            String gid = (String) fixture[0];
            Person[] p = (Person[]) fixture[1];
            List<Integer> codes = race(List.of(
                    () -> api.delete("/groups/" + gid, p[0]),
                    () -> api.patch("/groups/" + gid + "/members/" + p[0].id(), Map.of("role", "VIEWER"), p[1])));
            assertThat(codes).noneMatch(c -> c >= 500);
            assertThat(codes).contains(200);
        }
    }

    @Test
    void concurrentJoinsOfTheSameUserCreateOneMembership() throws Exception {
        Person owner = api.newPerson("race-join-owner");
        Person joiner = api.newPerson("race-join-user");
        JsonNode g = api.createGroup(owner, "Join race", "FAMILY");
        String code = g.path("inviteCode").asText();
        List<Integer> codes = race(List.of(
                () -> api.post("/groups/join", Map.of("inviteCode", code), joiner),
                () -> api.post("/groups/join", Map.of("inviteCode", code), joiner),
                () -> api.post("/groups/join", Map.of("inviteCode", code), joiner),
                () -> api.post("/groups/join", Map.of("inviteCode", code), joiner)));
        assertThat(codes).noneMatch(c -> c >= 500);
        assertThat(codes.stream().filter(c -> c == 201).count()).isEqualTo(1);
        assertThat(codes.stream().filter(c -> c == 200).count()).isEqualTo(3);
        assertThat(api.memberCount(g.path("id").asText())).isEqualTo(2);
    }
}
