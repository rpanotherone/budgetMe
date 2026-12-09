package com.spenticals.plans;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.function.Supplier;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

/**
 * A quick load check, not part of the normal run: {@code mvn test -Dtest=LoadCheckTest -Dspenticals.load=true}.
 * One account with 20,000 transactions, 20 callers at once; prints the response times of the screens that read most.
 */
@EnabledIfSystemProperty(named = "spenticals.load", matches = "true")
class LoadCheckTest {

    @Test
    void busiestReadsStayQuickWithALargeAccount() throws Exception {
        try (PlansApi api = PlansApi.start("--spenticals.recurring.job-enabled=false")) {
            var who = api.newPerson("load");
            String group = api.personalGroupId(who);
            api.exec("insert into transactions (id, group_id, category_id, user_id, amount, type, txn_date, "
                    + "description) select gen_random_uuid(), '" + group + "', '"
                    + PlansApi.systemId("expense.dining") + "', '" + who.id() + "', 100 + (i % 900), 'EXPENSE', "
                    + "current_date - (i % 365), 'row ' || i from generate_series(1, 20000) i");
            api.exec("analyze");

            String month = java.time.YearMonth.now().toString();
            run(api, "dashboard", () -> api.get("/groups/" + group + "/dashboard?month=" + month, who));
            run(api, "transactions", () -> api.get("/groups/" + group + "/transactions?size=50", who));
            run(api, "search", () -> api.get("/groups/" + group + "/transactions?q=row%20199", who));
            run(api, "summary", () -> api.get("/groups/" + group + "/transactions/summary?from="
                    + java.time.LocalDate.now().withDayOfMonth(1) + "&to=" + java.time.LocalDate.now(), who));
        }
    }

    private static void run(PlansApi api, String name, Supplier<HttpResponse<String>> call) throws Exception {
        var pool = Executors.newFixedThreadPool(20);
        try {
            call.get(); // warm up
            List<Future<Long>> pending = new ArrayList<>();
            for (int i = 0; i < 400; i++) {
                pending.add(pool.submit(() -> {
                    long start = System.nanoTime();
                    assertThat(call.get().statusCode()).isEqualTo(200);
                    return (System.nanoTime() - start) / 1_000_000;
                }));
            }
            List<Long> times = new ArrayList<>();
            for (Future<Long> f : pending) {
                times.add(f.get());
            }
            Collections.sort(times);
            System.out.printf("LOAD %-13s p50=%dms p95=%dms max=%dms%n", name, times.get(200), times.get(380),
                    times.get(399));
        } finally {
            pool.shutdownNow();
        }
    }
}
