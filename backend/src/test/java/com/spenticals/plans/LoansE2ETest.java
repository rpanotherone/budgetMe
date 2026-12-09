package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

/** Loans and repayments: balance, limits, roles and tenancy. */
class LoansE2ETest {

    private static PlansApi api;

    @BeforeAll
    static void start() throws Exception {
        api = PlansApi.start("--spenticals.recurring.job-enabled=false");
    }

    @AfterAll
    static void stop() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static Map<String, Object> loan() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("direction", "BORROWED");
        body.put("name", "Car loan");
        body.put("principal", "1000.00");
        body.put("interestRate", "9.1");
        body.put("emi", "100.00");
        body.put("startDate", LocalDate.now().minusMonths(2).toString());
        return body;
    }

    private static Map<String, Object> payment(String amount) {
        return Map.of("amount", amount, "paidOn", LocalDate.now().toString());
    }

    @Test
    void balanceIsTheAmountMinusRepaymentsAndNeverGoesBelowZero() {
        var p = api.newPerson("loan-a");
        String base = "/groups/" + api.personalGroupId(p) + "/loans";
        var created = api.post(base, loan(), p);
        assertThat(created.statusCode()).as(created.body()).isEqualTo(201);
        String id = data(created).path("id").asText();

        var paid = api.post(base + "/" + id + "/payments", payment("400.00"), p);
        assertThat(data(paid).path("outstanding").decimalValue()).isEqualByComparingTo("600.00");
        assertThat(api.post(base + "/" + id + "/payments", payment("600.01"), p).statusCode()).isEqualTo(400);
        var done = api.post(base + "/" + id + "/payments", payment("600.00"), p);
        assertThat(data(done).path("outstanding").decimalValue()).isEqualByComparingTo("0.00");

        String paymentId = data(done).path("payments").get(0).path("id").asText();
        var undone = api.delete(base + "/" + id + "/payments/" + paymentId, p);
        assertThat(data(undone).path("outstanding").decimalValue()).isGreaterThan(java.math.BigDecimal.ZERO);

        assertThat(api.delete(base + "/" + id, p).statusCode()).isEqualTo(200);
        assertThat(api.get(base, p).body()).doesNotContain(id);
    }

    @Test
    void badInputIsRefused() {
        var p = api.newPerson("loan-b");
        String base = "/groups/" + api.personalGroupId(p) + "/loans";
        for (var change : Map.of("direction", "GIVEN", "principal", "0", "interestRate", "101", "name", "  ").entrySet()) {
            var body = loan();
            body.put(change.getKey(), change.getValue());
            assertThat(api.post(base, body, p).statusCode()).as(change.getKey()).isEqualTo(400);
        }
        var body = loan();
        body.put("dueDate", LocalDate.now().minusYears(1).toString());
        assertThat(api.post(base, body, p).statusCode()).isEqualTo(400);
    }

    @Test
    void viewersReadOnlyAndOutsidersSeeNothing() {
        var owner = api.newPerson("loan-c");
        var viewer = api.newPerson("loan-d");
        var stranger = api.newPerson("loan-e");
        JsonNode group = api.createGroup(owner, "Flat", "FAMILY");
        api.addMember(owner, group, viewer, "VIEWER");
        String base = "/groups/" + group.path("id").asText() + "/loans";
        String id = data(api.post(base, loan(), owner)).path("id").asText();

        assertThat(api.get(base, viewer).statusCode()).isEqualTo(200);
        assertThat(api.post(base, loan(), viewer).statusCode()).isEqualTo(403);
        assertThat(api.post(base + "/" + id + "/payments", payment("1.00"), viewer).statusCode()).isEqualTo(403);
        assertThat(api.get(base, stranger).statusCode()).isEqualTo(404);
        String own = "/groups/" + api.personalGroupId(stranger) + "/loans/";
        assertThat(api.delete(own + id, stranger).statusCode()).isEqualTo(404);
    }
}
