package com.spenticals.transactions;

import static com.spenticals.transactions.TransactionsApi.systemId;
import static com.spenticals.transactions.TransactionsApi.txnBody;
import static com.spenticals.transactions.TransactionsApi.txns;
import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.transactions.TransactionsApi.Person;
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
 * Writes of one group are serialised by the group row lock and every update carries the version it read: of N parallel
 * updates of the same row with the same version exactly one wins and the others get 409; a parallel delete and update
 * never leave a half state.
 */
class TransactionsConcurrencyE2ETest {

    private static final String GROCERIES = systemId("expense.groceries");
    private static final int ROUNDS = 6;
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

    private static Map<String, Object> body(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) {
            m.put((String) kv[i], kv[i + 1]);
        }
        return m;
    }

    @Test
    void twoParallelUpdatesOfTheSameRowWithTheSameVersionExactlyOneWins() throws Exception {
        Person admin = api.newPerson("race-upd");
        JsonNode group = api.createGroup(admin, "Race upd", "FAMILY");
        Person editor = api.newPerson("race-upd-e");
        api.addMember(admin, group, editor, "ADMIN");
        String gid = group.path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String id = api.expense(admin, gid, 10, GROCERIES, "2026-11-10", "start").path("id").asText();
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.patch(txns(gid) + "/" + id, body("version", 0, "amount", 111), admin),
                    () -> api.patch(txns(gid) + "/" + id, body("version", 0, "amount", 222), editor));
            List<Integer> codes = race(requests);
            assertThat(count(codes, 200)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 409)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(api.scalar("select version from transactions where id = ?::uuid", id)).isEqualTo(1);
            assertThat(api.scalar("select amount from transactions where id = ?::uuid", id)).isIn(111L, 222L);
        }
    }

    @Test
    void manyParallelUpdatesWithTheSameVersionLeaveOneWinnerAndAConsistentRow() throws Exception {
        Person admin = api.newPerson("race-many");
        String gid = api.createGroup(admin, "Race many", "FAMILY").path("id").asText();
        String id = api.expense(admin, gid, 10, GROCERIES, "2026-11-10", "start").path("id").asText();
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (int i = 1; i <= 8; i++) {
            int amount = 100 + i;
            requests.add(() -> api.patch(txns(gid) + "/" + id, body("version", 0, "amount", amount, "description", "writer " + amount), admin));
        }
        List<Integer> codes = race(requests);
        assertThat(count(codes, 200)).as("%s", codes).isEqualTo(1);
        assertThat(count(codes, 409)).as("%s", codes).isEqualTo(7);
        // amount and description belong to the same writer (no mixed row)
        assertThat(api.text("select (amount::int)::text = substring(description from 8) from transactions where id = ?::uuid", id)).isEqualTo("t");
        assertThat(api.scalar("select version from transactions where id = ?::uuid", id)).isEqualTo(1);
    }

    @Test
    void parallelDeleteAndUpdateNeverLeaveAnUpdatedDeletedRowAndTheLoserGets404Or200() throws Exception {
        Person admin = api.newPerson("race-del");
        String gid = api.createGroup(admin, "Race del", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String id = api.expense(admin, gid, 10, GROCERIES, "2026-11-10", "start").path("id").asText();
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.delete(txns(gid) + "/" + id, admin),
                    () -> api.patch(txns(gid) + "/" + id, body("version", 0, "amount", 77), admin));
            List<Integer> codes = race(requests);
            assertThat(count(codes, 200)).as("round %d: %s", round, codes).isGreaterThanOrEqualTo(1);
            assertThat(codes).as("round %d: %s", round, codes).allMatch(c -> c == 200 || c == 404);
            assertThat(api.scalar("select count(*) from transactions where id = ?::uuid and deleted_at is not null", id)).isEqualTo(1);
        }
    }

    @Test
    void twoParallelDeletesOfTheSameRowExactlyOneSucceeds() throws Exception {
        Person admin = api.newPerson("race-del2");
        String gid = api.createGroup(admin, "Race del2", "FAMILY").path("id").asText();
        for (int round = 0; round < ROUNDS; round++) {
            String id = api.expense(admin, gid, 10, GROCERIES, "2026-11-10", "start").path("id").asText();
            List<Supplier<HttpResponse<String>>> requests = List.of(
                    () -> api.delete(txns(gid) + "/" + id, admin),
                    () -> api.delete(txns(gid) + "/" + id, admin),
                    () -> api.delete(txns(gid) + "/" + id, admin));
            List<Integer> codes = race(requests);
            assertThat(count(codes, 200)).as("round %d: %s", round, codes).isEqualTo(1);
            assertThat(count(codes, 404)).as("round %d: %s", round, codes).isEqualTo(2);
        }
    }

    @Test
    void parallelCreatesAllSucceedAndAreAllCounted() throws Exception {
        Person admin = api.newPerson("race-create");
        String gid = api.createGroup(admin, "Race create", "FAMILY").path("id").asText();
        List<Supplier<HttpResponse<String>>> requests = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            requests.add(() -> api.post(txns(gid), txnBody("EXPENSE", 5, GROCERIES, "2026-11-10", "parallel"), admin));
        }
        List<Integer> codes = race(requests);
        assertThat(count(codes, 201)).as("%s", codes).isEqualTo(10);
        JsonNode page = TransactionsApi.data(api.get(txns(gid), admin));
        assertThat(page.path("totalCount").asInt()).isEqualTo(10);
        assertThat(page.path("totals").path("expense").decimalValue()).isEqualByComparingTo("50");
    }
}
