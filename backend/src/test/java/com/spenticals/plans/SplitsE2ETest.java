package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class SplitsE2ETest {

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

    private static Map<String, Object> share(PlansApi.Person p, String value) {
        return value == null ? Map.of("userId", p.id()) : Map.of("userId", p.id(), "value", value);
    }

    private static Map<String, Object> split(PlansApi.Person payer, String amount, String mode,
            List<Map<String, Object>> shares) {
        return Map.of("description", "Dinner", "amount", amount, "date", "2026-11-10", "paidBy", payer.id(),
                "mode", mode, "shares", shares);
    }

    private static String net(JsonNode overview, PlansApi.Person p) {
        for (JsonNode b : overview.path("balances")) {
            if (b.path("userId").asText().equals(p.id().toString())) {
                return b.path("net").decimalValue().toPlainString();
            }
        }
        return null;
    }

    @Test
    void sharesBalanceToThePaisaAndSettleUp() {
        var a = api.newPerson("split-a");
        var b = api.newPerson("split-b");
        var c = api.newPerson("split-c");
        var viewer = api.newPerson("split-v");
        var stranger = api.newPerson("split-s");
        var group = api.createGroup(a, "Trip", "FAMILY");
        api.addMember(a, group, b, "EDITOR");
        api.addMember(a, group, c, "EDITOR");
        api.addMember(a, group, viewer, "VIEWER");
        String base = "/groups/" + group.path("id").asText() + "/splits";
        var three = List.of(share(a, null), share(b, null), share(c, null));

        assertThat(api.post(base, split(a, "100.00", "EQUAL", three), a).statusCode()).isEqualTo(201);
        JsonNode view = data(api.get(base, viewer));
        assertThat(net(view, a)).isEqualTo("66.66");
        assertThat(net(view, b)).isEqualTo("-33.33");
        assertThat(net(view, c)).isEqualTo("-33.33");
        assertThat(view.path("transfers")).hasSize(2);

        // bad requests
        assertThat(api.post(base, split(a, "100", "EXACT", List.of(share(a, "50"), share(b, "49.99"))), a)
                .statusCode()).isEqualTo(400);
        assertThat(api.post(base, split(a, "100", "PERCENT", List.of(share(a, "50"), share(b, "51"))), a)
                .statusCode()).isEqualTo(400);
        assertThat(api.post(base, split(a, "100", "EQUAL", List.of(share(a, null), share(a, null))), a)
                .statusCode()).isEqualTo(400);
        assertThat(api.post(base, split(a, "100", "EQUAL", List.of(share(stranger, null))), a).statusCode())
                .isEqualTo(404);
        assertThat(api.post(base, split(a, "100", "EQUAL", three), viewer).statusCode()).isEqualTo(403);
        assertThat(api.get(base, stranger).statusCode()).isEqualTo(404);

        // percentages that do not divide evenly still add up
        assertThat(api.post(base, split(b, "0.01", "PERCENT",
                List.of(share(a, "33.33"), share(b, "33.33"), share(c, "33.34"))), b).statusCode()).isEqualTo(201);

        // settle everything the server suggests
        for (JsonNode t : data(api.get(base, a)).path("transfers")) {
            assertThat(api.post(base + "/settlements", Map.of("fromUser", t.path("from").path("userId").asText(),
                    "toUser", t.path("to").path("userId").asText(), "amount", t.path("amount").decimalValue(),
                    "date", "2026-11-11"), a).statusCode()).isEqualTo(201);
        }
        view = data(api.get(base, a));
        assertThat(view.path("transfers")).isEmpty();
        view.path("balances").forEach(x -> assertThat(x.path("net").decimalValue().signum()).isZero());

        // editors delete their own, admins anything
        String first = view.path("splits").get(0).path("id").asText();
        assertThat(api.delete(base + "/" + first, c).statusCode()).isEqualTo(403);
        assertThat(api.delete(base + "/" + first, a).statusCode()).isEqualTo(200);
        String paid = view.path("settlements").get(0).path("id").asText();
        assertThat(api.delete(base + "/settlements/" + paid, a).statusCode()).isEqualTo(200);
        assertThat(api.delete(base + "/settlements/" + paid, a).statusCode()).isEqualTo(404);
    }

    @Test
    void personalGroupsHaveNoSplits() {
        var a = api.newPerson("split-p");
        assertThat(api.get("/groups/" + api.personalGroupId(a) + "/splits", a).statusCode()).isEqualTo(400);
    }
}
