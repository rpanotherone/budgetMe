package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** Concurrency cases (catalogue IDs CC-API-xx): parallel logins, logout/refresh races, mixed traffic. */
class LoginLogoutConcurrencyE2ETest {

    private static AuthApiHarness api;
    private static ExecutorService pool;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory();
        pool = Executors.newVirtualThreadPerTaskExecutor();
    }

    @AfterAll
    static void done() throws Exception {
        if (pool != null) {
            pool.shutdownNow();
        }
        if (api != null) {
            api.close();
        }
    }

    /** Runs all tasks released together by a latch and returns their results in order. */
    private static <T> List<T> race(List<Callable<T>> tasks) throws Exception {
        CountDownLatch ready = new CountDownLatch(tasks.size());
        CountDownLatch go = new CountDownLatch(1);
        List<Future<T>> futures = new ArrayList<>();
        for (Callable<T> t : tasks) {
            futures.add(pool.submit(() -> {
                ready.countDown();
                go.await();
                return t.call();
            }));
        }
        assertThat(ready.await(10, TimeUnit.SECONDS)).isTrue();
        go.countDown();
        List<T> out = new ArrayList<>();
        for (Future<T> f : futures) {
            out.add(f.get(60, TimeUnit.SECONDS));
        }
        return out;
    }

    @Test
    @DisplayName("CC-API-01 20 parallel logins of one user: all 200, 20 distinct usable refresh tokens")
    void parallelLoginsOfOneUser() throws Exception {
        String email = uniqueEmail("cc01");
        api.register(email);
        List<Callable<HttpResponse<String>>> tasks = new ArrayList<>();
        for (int i = 0; i < 20; i++) {
            tasks.add(() -> api.login(email, PASSWORD));
        }
        List<HttpResponse<String>> results = race(tasks);
        Set<String> tokens = new HashSet<>();
        for (HttpResponse<String> r : results) {
            assertThat(r.statusCode()).isEqualTo(200);
            tokens.add(data(r).path("refreshToken").asText());
        }
        assertThat(tokens).hasSize(20);
        for (String t : tokens) {
            assertThat(api.refresh(t).statusCode()).isEqualTo(200);
        }
    }

    @Test
    @DisplayName("CC-API-02 parallel refresh of ONE token: exactly one winner (rotation is atomic)")
    void parallelRefreshExactlyOneWins() throws Exception {
        String email = uniqueEmail("cc02");
        api.register(email);
        for (int round = 0; round < 10; round++) {
            String t = api.loginOk(email, PASSWORD).path("refreshToken").asText();
            List<Callable<Integer>> tasks = new ArrayList<>();
            for (int i = 0; i < 8; i++) {
                tasks.add(() -> api.refresh(t).statusCode());
            }
            List<Integer> codes = race(tasks);
            assertThat(codes.stream().filter(c -> c == 200).count()).as("round " + round + " " + codes).isEqualTo(1);
            assertThat(codes.stream().filter(c -> c == 401).count()).isEqualTo(7);
        }
    }

    @Test
    @DisplayName("CC-API-03 logout racing refresh of the same token: logout always 200, at most one refresh wins,"
            + " the old token is dead afterwards")
    void logoutVersusRefreshRace() throws Exception {
        String email = uniqueEmail("cc03");
        api.register(email);
        int refreshWins = 0;
        for (int round = 0; round < 25; round++) {
            String t = api.loginOk(email, PASSWORD).path("refreshToken").asText();
            List<Callable<HttpResponse<String>>> tasks = List.of(() -> api.refresh(t), () -> api.logout(t),
                    () -> api.refresh(t), () -> api.logout(t));
            List<HttpResponse<String>> r = race(tasks);
            assertThat(r.get(1).statusCode()).isEqualTo(200);
            assertThat(r.get(3).statusCode()).isEqualTo(200);
            int wins = 0;
            for (int i : new int[] {0, 2}) {
                int sc = r.get(i).statusCode();
                assertThat(sc).as("round " + round).isIn(200, 401);
                if (sc == 200) {
                    wins++;
                }
            }
            assertThat(wins).as("at most one refresh may win").isLessThanOrEqualTo(1);
            refreshWins += wins;
            assertThat(api.refresh(t).statusCode()).as("original token must be dead after the race").isEqualTo(401);
        }
        // sanity: the race is real (both outcomes are legal; this only documents which happened)
        System.out.println("[CC-API-03] refresh won " + refreshWins + "/25 rounds");
    }

    @Test
    @DisplayName("CC-API-04 parallel double logout of one token: both 200")
    void parallelDoubleLogout() throws Exception {
        String email = uniqueEmail("cc04");
        api.register(email);
        String t = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 10; i++) {
            tasks.add(() -> api.logout(t).statusCode());
        }
        assertThat(race(tasks)).containsOnly(200);
        assertThat(api.refresh(t).statusCode()).isEqualTo(401);
    }

    @Test
    @DisplayName("CC-API-05 parallel logout of one session never affects the user's other session")
    void parallelLogoutsKeepOtherSessions() throws Exception {
        String email = uniqueEmail("cc05");
        api.register(email);
        String doomed = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        String keeper = api.loginOk(email, PASSWORD).path("refreshToken").asText();
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            tasks.add(() -> api.logout(doomed).statusCode());
        }
        race(tasks);
        assertThat(api.refresh(doomed).statusCode()).isEqualTo(401);
        assertThat(api.refresh(keeper).statusCode()).isEqualTo(200);
    }

    @Test
    @DisplayName("CC-API-06 mixed parallel traffic (good/bad logins, logouts, garbage): only 200/400/401, never 5xx")
    void mixedTrafficNoServerErrors() throws Exception {
        String email = uniqueEmail("cc06");
        api.register(email);
        List<Callable<Integer>> tasks = new ArrayList<>();
        for (int i = 0; i < 40; i++) {
            final int n = i;
            tasks.add(switch (n % 4) {
                case 0 -> () -> api.login(email, PASSWORD).statusCode();
                case 1 -> () -> api.login(email, "wrong-" + n).statusCode();
                case 2 -> () -> api.logout("garbage-" + n).statusCode();
                default -> () -> api.refresh("garbage-" + n).statusCode();
            });
        }
        List<Integer> codes = race(tasks);
        assertThat(codes).allSatisfy(c -> assertThat(c).isIn(200, 400, 401));
        assertThat(codes.stream().filter(c -> c >= 500).count()).isZero();
    }
}
