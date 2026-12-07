package com.spenticals.categories;

import static com.spenticals.categories.CategoriesApi.cats;
import static com.spenticals.categories.CategoriesApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.categories.CategoriesApi.Person;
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
 * Writes of one group are serialised by the group row lock taken in the service, so name checks cannot be raced:
 * however many requests ask for the same sibling name at the same instant, exactly one wins and the rest get 409.
 */
class CategoriesConcurrencyE2ETest {

    private static final int ROUNDS = 8;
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

    private static long count(List<Integer> codes, int status) {
        return codes.stream().filter(c -> c == status).count();
    }

    @Test
    void parallelCreatesOfTheSameSiblingNameYieldExactlyOneCategory() throws Exception {
        Person admin = api.newPerson("race-same");
        String gid = api.createGroup(admin, "Race", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String name = "Pets " + round;
            String[] variants = {name, name.toUpperCase(), name.toLowerCase(), " " + name + " ", name, name.toUpperCase()};
            List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
            for (String v : variants) {
                requests.add(() -> api.post(cats(gid), Map.of("name", v, "type", "EXPENSE"), admin));
            }
            List<Integer> codes = race(requests);
            assertThat(count(codes, 201)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("round %d: %s", round, codes).isEqualTo(variants.length - 1);
            assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid and lower(name) = lower(?)", gid, name))
                    .isEqualTo(1);
        }
    }

    @Test
    void parallelCreatesBySeveralEditorsOfOneGroupAreSerialisedToo() throws Exception {
        Person admin = api.newPerson("race-ed-admin");
        JsonNode group = api.createGroup(admin, "Race editors", "FAMILY");
        String gid = group.path("id").asText();
        List<Person> editors = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            Person e = api.newPerson("race-ed" + i);
            api.addMember(admin, group, e, "EDITOR");
            editors.add(e);
        }
        for (int round = 0; round < ROUNDS; round++) {
            String name = "Shared " + round;
            List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
            for (Person e : editors) {
                requests.add(() -> api.post(cats(gid), Map.of("name", name, "type", "INCOME"), e));
            }
            List<Integer> codes = race(requests);
            assertThat(count(codes, 201)).as("%s", codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("%s", codes).isEqualTo(editors.size() - 1);
        }
    }

    @Test
    void creatingTheSameNameAsASystemCategoryInParallelNeverSucceeds() throws Exception {
        Person admin = api.newPerson("race-sys");
        String gid = api.createGroup(admin, "Race system", "FAMILY").path("id").asText();
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            requests.add(() -> api.post(cats(gid), Map.of("name", "groceries", "type", "EXPENSE"), admin));
        }
        assertThat(count(race(requests), 409)).isEqualTo(6);
        assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid", gid)).isZero();
    }

    @Test
    void renameAndCreateRacingForOneNameLeaveOneOwner() throws Exception {
        Person admin = api.newPerson("race-rename");
        String gid = api.createGroup(admin, "Race rename", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String old = "Old " + round;
            String target = "Target " + round;
            String id = api.createCategory(admin, gid, old, "EXPENSE", null).path("id").asText();
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.patch(cats(gid) + "/" + id, Map.of("name", target), admin),
                    () -> api.post(cats(gid), Map.of("name", target, "type", "EXPENSE"), admin));
            List<Integer> codes = race(requests);
            assertThat(codes).as("round %d", round).containsAnyOf(409).containsAnyOf(200, 201);
            assertThat(api.scalar("select count(*) from categories where group_id = ?::uuid and lower(name) = lower(?)", gid, target))
                    .isEqualTo(1);
        }
    }

    @Test
    void archivingAParentRacingWithCreatingAChildNeverLeavesAnActiveChildUnderAnArchivedParent() throws Exception {
        Person admin = api.newPerson("race-archive");
        String gid = api.createGroup(admin, "Race archive", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String parent = api.createCategory(admin, gid, "Parent " + round, "EXPENSE", null).path("id").asText();
            String childName = "Child " + round;
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.post(cats(gid) + "/" + parent + "/archive", null, admin),
                    () -> api.post(cats(gid), Map.of("name", childName, "type", "EXPENSE", "parentId", parent), admin));
            List<Integer> codes = race(requests);
            assertThat(codes).as("round %d", round).hasSize(2);
            assertThat(api.scalar("select count(*) from categories c join categories p on p.id = c.parent_id "
                    + "where c.group_id = ?::uuid and c.archived_at is null and p.archived_at is not null", gid))
                    .as("round %d: %s", round, codes).isZero();
        }
    }

    @Test
    void parallelCreatesInDifferentGroupsDoNotBlockOrConflict() throws Exception {
        List<Person> people = new ArrayList<>();
        List<String> groups = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            Person p = api.newPerson("race-iso" + i);
            people.add(p);
            groups.add(api.createGroup(p, "Iso " + i, "FAMILY").path("id").asText());
        }
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            Person p = people.get(i);
            String gid = groups.get(i);
            requests.add(() -> api.post(cats(gid), Map.of("name", "Same name", "type", "EXPENSE", "parentId", systemId("expense.travel")), p));
        }
        assertThat(count(race(requests), 201)).isEqualTo(4);
    }
}
