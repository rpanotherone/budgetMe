package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class RulesE2ETest {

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

    @Test
    void rulesAreStoredValidatedAndScoped() {
        var owner = api.newPerson("rule-a");
        var viewer = api.newPerson("rule-b");
        var stranger = api.newPerson("rule-c");
        var group = api.createGroup(owner, "Flat", "FAMILY");
        api.addMember(owner, group, viewer, "VIEWER");
        String base = "/groups/" + group.path("id").asText() + "/rules";
        var keyword = Map.of("kind", "KEYWORD", "keyword", "swiggy",
                "categoryId", PlansApi.systemId("expense.dining"));

        assertThat(api.post(base, keyword, owner).statusCode()).isEqualTo(201);
        assertThat(api.post(base, Map.of("kind", "LARGE", "amount", "5000"), owner).statusCode()).isEqualTo(201);
        assertThat(api.post(base, Map.of("kind", "LARGE", "amount", "0"), owner).statusCode()).isEqualTo(400);
        assertThat(api.post(base, Map.of("kind", "KEYWORD", "keyword", " ",
                "categoryId", PlansApi.systemId("expense.dining")), owner).statusCode()).isEqualTo(400);
        assertThat(api.post(base, Map.of("kind", "KEYWORD", "keyword", "x", "categoryId", UUID.randomUUID()), owner)
                .statusCode()).isEqualTo(404);
        assertThat(api.post(base, keyword, viewer).statusCode()).isEqualTo(403);
        assertThat(api.get(base, stranger).statusCode()).isEqualTo(404);

        var list = data(api.get(base, viewer));
        assertThat(list).hasSize(2);
        String id = list.get(0).path("id").asText();
        assertThat(api.delete(base + "/" + id, viewer).statusCode()).isEqualTo(403);
        assertThat(api.delete(base + "/" + id, owner).statusCode()).isEqualTo(200);
        assertThat(data(api.get(base, owner))).hasSize(1);
    }
}
