package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Backlog G-7: the POST /groups/join rate limit against a REAL Redis (SPENTICALS_TEST_REDIS_URL, skipped when unreachable,
 * hard failure with SPENTICALS_TEST_REQUIRE_REDIS=true). Per-user limit 3 in the 15-minute window; the per-IP limit is
 * raised so the shared loopback counter (which outlives a run) never trips. Users are unique per run.
 */
class GroupJoinRedisE2ETest {

    private static AuthApiHarness api;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.redisReal("--spenticals.security.group-join-throttle.max-attempts-per-user=3",
                "--spenticals.security.group-join-throttle.max-attempts-per-ip=1000000");
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private HttpResponse<String> join(String token, String code) {
        return api.raw("POST", "/groups/join", "application/json", "{\"inviteCode\":\"" + code + "\"}", token);
    }

    @Test
    @DisplayName("G7-01 the fourth join attempt of one user is 429 with Retry-After on live Redis; another user is not affected")
    void joinThrottleOnRealRedis() {
        String a = api.register(uniqueEmail("g7a")).path("accessToken").asText();
        String b = api.register(uniqueEmail("g7b")).path("accessToken").asText();
        for (int i = 0; i < 3; i++) {
            assertThat(join(a, "ABCDEFGHJKMN").statusCode()).as("attempt " + (i + 1)).isEqualTo(404);
        }
        HttpResponse<String> blocked = join(a, "ABCDEFGHJKMN");
        assertThat(blocked.statusCode()).as(blocked.body()).isEqualTo(429);
        assertThat(header(blocked, "Retry-After")).isNotNull().matches("[0-9]+");
        assertThat(Long.parseLong(header(blocked, "Retry-After"))).isBetween(1L, 15L * 60);
        assertThat(json(blocked).path("success").asBoolean(true)).isFalse();
        // fixed window: still blocked, even for a code that would otherwise be refused 404
        assertThat(join(a, "ZZZZZZZZZZZZ").statusCode()).isEqualTo(429);
        // the limit is per user: the other user still gets the normal 404
        assertThat(join(b, "ABCDEFGHJKMN").statusCode()).isEqualTo(404);
    }
}
