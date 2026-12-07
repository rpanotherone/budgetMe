package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Backlog G-8: a failure INSIDE the real registration transaction. A trigger on the scratch database makes the
 * PERSONAL-group insert fail (a genuine database error, not a mock), after the user row was already flushed. The whole
 * registration must roll back: error response, no user row, no group row, no tokens; and the same e-mail registers
 * normally once the fault is removed.
 */
class RegistrationFailureE2ETest {

    private static AuthApiHarness api;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory();
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private void exec(String sql) throws Exception {
        try (Connection c = api.db.connect(); Statement s = c.createStatement()) {
            s.execute(sql);
        }
    }

    private long count(String sql) throws Exception {
        try (Connection c = api.db.connect(); Statement s = c.createStatement(); ResultSet rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getLong(1);
        }
    }

    @Test
    @DisplayName("G8-01 a database failure creating the personal group rolls the whole registration back")
    void personalGroupFailureRollsBackTheUser() throws Exception {
        String email = uniqueEmail("g8");
        exec("create function spenticals_test_fail() returns trigger language plpgsql as $$ begin "
                + "raise exception 'forced failure'; end $$");
        exec("create trigger spenticals_test_fail_trg before insert on groups for each row execute function spenticals_test_fail()");
        try {
            var failed = api.post("/auth/register", Map.of("email", email, "password", PASSWORD, "fullName", "Fail Test"));
            assertThat(failed.statusCode()).as(failed.body()).isEqualTo(500);
            assertThat(failed.body()).doesNotContain("accessToken").doesNotContain("forced failure")
                    .doesNotContain("spenticals_test_fail");
            assertThat(count("select count(*) from users where lower(email) = lower('" + email + "')")).isZero();
            assertThat(count("select count(*) from groups g where g.type = 'PERSONAL'")).isZero();
        } finally {
            exec("drop trigger spenticals_test_fail_trg on groups");
            exec("drop function spenticals_test_fail()");
        }
        // nothing is left behind that blocks the person: the same e-mail registers cleanly now
        var ok = api.post("/auth/register", Map.of("email", email, "password", PASSWORD, "fullName", "Fail Test"));
        assertThat(ok.statusCode()).as(ok.body()).isEqualTo(201);
        assertThat(count("select count(*) from users where lower(email) = lower('" + email + "')")).isEqualTo(1);
        assertThat(count("select count(*) from groups g where g.type = 'PERSONAL'")).isEqualTo(1);
    }
}
