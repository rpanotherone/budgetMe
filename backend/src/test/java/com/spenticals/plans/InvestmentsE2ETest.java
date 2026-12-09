package com.spenticals.plans;

import static com.spenticals.plans.PlansApi.data;
import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

class InvestmentsE2ETest {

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

    private static Map<String, Object> holding() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", "Index fund");
        body.put("type", "MF");
        body.put("invested", "10000.00");
        body.put("startDate", LocalDate.now().minusMonths(1).toString());
        return body;
    }

    @Test
    void valueStartsAtWhatWasPutInAndCanBeUpdatedByHand() {
        var p = api.newPerson("inv-a");
        String base = "/groups/" + api.personalGroupId(p) + "/investments";
        var created = api.post(base, holding(), p);
        assertThat(created.statusCode()).as(created.body()).isEqualTo(201);
        assertThat(data(created).path("currentValue").decimalValue()).isEqualByComparingTo("10000.00");
        String id = data(created).path("id").asText();

        var updated = api.patch(base + "/" + id, Map.of("currentValue", "0"), p);
        assertThat(data(updated).path("currentValue").decimalValue()).isEqualByComparingTo("0");
        assertThat(api.patch(base + "/" + id, Map.of("currentValue", "-1"), p).statusCode()).isEqualTo(400);
        assertThat(api.delete(base + "/" + id, p).statusCode()).isEqualTo(200);
        assertThat(api.get(base, p).body()).doesNotContain(id);
    }

    @Test
    void badInputRolesAndTenancy() {
        var owner = api.newPerson("inv-b");
        var viewer = api.newPerson("inv-c");
        var stranger = api.newPerson("inv-d");
        var group = api.createGroup(owner, "Flat", "FAMILY");
        api.addMember(owner, group, viewer, "VIEWER");
        String base = "/groups/" + group.path("id").asText() + "/investments";
        var zero = holding();
        zero.put("invested", "0");
        assertThat(api.post(base, zero, owner).statusCode()).isEqualTo(400);
        var type = holding();
        type.put("type", "CRYPTO");
        assertThat(api.post(base, type, owner).statusCode()).isEqualTo(400);
        assertThat(api.post(base, holding(), viewer).statusCode()).isEqualTo(403);
        assertThat(api.get(base, viewer).statusCode()).isEqualTo(200);
        assertThat(api.get(base, stranger).statusCode()).isEqualTo(404);
    }
}
