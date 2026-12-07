package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.allocs;
import static com.spenticals.plans.PlansApi.plans;
import static com.spenticals.plans.PlansApi.systemId;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.plans.PlansApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.LinkedHashMap;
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
 * Writes of one group are serialised by the group row lock taken in the services: allocations that together would
 * exceed the plan total can never both be saved, and two creates for one month never both succeed.
 */
class PlansConcurrencyE2ETest {

    private static final int ROUNDS = 6;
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

    private static long count(List<Integer> codes, int... statuses) {
        return codes.stream().filter(c -> {
            for (int s : statuses) {
                if (c == s) {
                    return true;
                }
            }
            return false;
        }).count();
    }

    private static Map<String, Object> body(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put((String) kv[i], kv[i + 1]);
        }
        return m;
    }

    @Test
    void twoParallelAllocationWritesThatTogetherExceedTheTotalExactlyOneWins() throws Exception {
        Person admin = api.newPerson("race-alloc");
        JsonNode group = api.createGroup(admin, "Race alloc", "FAMILY");
        Person editor = api.newPerson("race-alloc-e");
        api.addMember(admin, group, editor, "EDITOR");
        String gid = group.path("id").asText();
        String[] cats = {systemId("expense.groceries"), systemId("expense.dining"), systemId("expense.transport"),
                systemId("expense.utilities"), systemId("expense.health"), systemId("expense.education")};
        for (int round = 0; round < ROUNDS; round++) {
            String plan = api.createPlan(admin, gid, 2026, 1 + round, 1000).path("id").asText();
            String c1 = cats[round % cats.length];
            String c2 = cats[(round + 1) % cats.length];
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.put(allocs(gid, plan) + "/" + c1, body("amount", 600), admin),
                    () -> api.put(allocs(gid, plan) + "/" + c2, body("amount", 600), editor));
            List<Integer> codes = race(requests);
            assertThat(count(codes, 201)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(api.scalar("select coalesce(sum(allocated_amount), 0) from budget_allocations where plan_id = ?::uuid", plan))
                    .isEqualTo(600);
        }
    }

    @Test
    void manyParallelAllocationWritesNeverBreakTheTotal() throws Exception {
        Person admin = api.newPerson("race-many");
        JsonNode group = api.createGroup(admin, "Race many", "FAMILY");
        String gid = group.path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 1000).path("id").asText();
        String[] cats = {systemId("expense.groceries"), systemId("expense.dining"), systemId("expense.transport"),
                systemId("expense.utilities"), systemId("expense.health"), systemId("expense.education"),
                systemId("expense.shopping"), systemId("expense.entertainment")};
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (String c : cats) {
            requests.add(() -> api.put(allocs(gid, plan) + "/" + c, body("amount", 300), admin)); // 8 x 300 vs total 1000
        }
        List<Integer> codes = race(requests);
        assertThat(count(codes, 201)).as("%s", codes).isEqualTo(3); // 3 x 300 = 900 fits, a 4th would be 1200
        assertThat(count(codes, 409)).as("%s", codes).isEqualTo(5);
        assertThat(api.scalar("select coalesce(sum(allocated_amount), 0) from budget_allocations where plan_id = ?::uuid", plan))
                .isEqualTo(900);
    }

    @Test
    void allocationWriteRacingAPlanTotalReductionNeverLeavesAllocationsAboveTheTotal() throws Exception {
        Person admin = api.newPerson("race-total");
        String gid = api.createGroup(admin, "Race total", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String plan = api.createPlan(admin, gid, 2026, 1 + round, 1000).path("id").asText();
            api.putAllocation(admin, gid, plan, systemId("expense.groceries"), 100);
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.put(allocs(gid, plan) + "/" + systemId("expense.dining"), body("amount", 800), admin),
                    () -> api.patch(plans(gid) + "/" + plan, body("totalAmount", 500), admin));
            List<Integer> codes = race(requests);
            assertThat(count(codes, 200, 201)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(api.scalar("select count(*) from plans p where p.id = ?::uuid and p.total_amount < "
                    + "(select coalesce(sum(allocated_amount), 0) from budget_allocations where plan_id = p.id)", plan)).isZero();
        }
    }

    @Test
    void parallelCreatesForTheSameMonthYieldExactlyOnePlan() throws Exception {
        Person admin = api.newPerson("race-month");
        JsonNode group = api.createGroup(admin, "Race month", "FAMILY");
        String gid = group.path("id").asText();
        Person editor = api.newPerson("race-month-e");
        api.addMember(admin, group, editor, "EDITOR");
        for (int round = 0; round < ROUNDS; round++) {
            int month = 1 + round;
            List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
            for (int i = 0; i < 4; i++) {
                Person who = i % 2 == 0 ? admin : editor;
                requests.add(() -> api.post(plans(gid), body("year", 2027, "month", month, "totalAmount", 10), who));
            }
            List<Integer> codes = race(requests);
            assertThat(count(codes, 201)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("round %d: %s", round, codes).isEqualTo(3);
            assertThat(api.scalar("select count(*) from plans where group_id = ?::uuid and start_date = ?::date and archived_at is null",
                    gid, "2027-" + String.format("%02d", month) + "-01")).isEqualTo(1);
        }
    }

    @Test
    void parallelBulkReplacesLeaveExactlyOneCompleteSet() throws Exception {
        Person admin = api.newPerson("race-bulk");
        String gid = api.createGroup(admin, "Race bulk", "FAMILY").path("id").asText();
        String plan = api.createPlan(admin, gid, 2026, 11, 1000).path("id").asText();
        Map<String, Object> setA = body("allocations", List.of(
                body("categoryId", systemId("expense.groceries"), "amount", 400),
                body("categoryId", systemId("expense.dining"), "amount", 400)));
        Map<String, Object> setB = body("allocations", List.of(
                body("categoryId", systemId("expense.transport"), "amount", 300),
                body("categoryId", systemId("expense.utilities"), "amount", 300),
                body("categoryId", systemId("expense.health"), "amount", 300)));
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            Map<String, Object> set = i % 2 == 0 ? setA : setB;
            requests.add(() -> api.put(allocs(gid, plan), set, admin));
        }
        List<Integer> codes = race(requests);
        assertThat(count(codes, 200)).as("%s", codes).isEqualTo(6);
        long n = api.scalar("select count(*) from budget_allocations where plan_id = ?::uuid", plan);
        long sum = api.scalar("select sum(allocated_amount) from budget_allocations where plan_id = ?::uuid", plan);
        assertThat((n == 2 && sum == 800) || (n == 3 && sum == 900)).as("n=%d sum=%d", n, sum).isTrue();
    }
}
