package com.spenticals.groups;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.groups.GroupsApi.Person;
import com.fasterxml.jackson.databind.JsonNode;
import java.sql.SQLException;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** Security audit trail (17-lite, V7) end to end: real app, real Postgres. Rows carry ids and IP only. */
class SecurityAuditE2ETest {

    private static GroupsApi api;

    @BeforeAll
    static void start() throws SQLException {
        api = GroupsApi.start("--spenticals.security.login-throttle.max-failures-per-ip=1000000");
    }

    @AfterAll
    static void stop() throws SQLException {
        if (api != null) {
            api.close();
        }
    }

    /** Rows are written asynchronously by one FIFO worker: flush it, then count. */
    private static long count(String where, Object... p) throws Exception {
        api.ctx.getBean(com.spenticals.audit.service.SecurityAuditService.class).awaitIdle();
        return api.scalar("select count(*) from security_audit_event where " + where, p);
    }

    @Test
    @DisplayName("AUD-01 login success and failure are recorded; the failure has no user id, both the client IP, no identifier")
    void loginSuccessAndFailure() throws Exception {
        Person p = api.newPerson("aud-login");
        var bad = api.call("POST", "/auth/login", Map.of("username", p.email(), "password", "Wrong-Password1!"), null);
        assertThat(bad.statusCode()).isEqualTo(401);
        var ok = api.call("POST", "/auth/login", Map.of("username", p.email(), "password", GroupsApi.PASSWORD), null);
        assertThat(ok.statusCode()).isEqualTo(200);

        assertThat(count("event_type='LOGIN' and outcome='SUCCESS' and user_id=?::uuid", p.id().toString())).isEqualTo(1);
        assertThat(api.text("select ip_address from security_audit_event where user_id=?::uuid and event_type='LOGIN'",
                p.id().toString())).isNotBlank();
        assertThat(count("event_type='LOGIN' and outcome='FAILURE' and user_id is null and ip_address is not null"))
                .isGreaterThanOrEqualTo(1);
        // no e-mail, no password, no token anywhere in the table
        assertThat(api.scalar("select count(*) from security_audit_event e where e::text ilike '%' || ? || '%'",
                p.email().substring(0, p.email().indexOf('@')))).isZero();
    }

    @Test
    @DisplayName("AUD-02 logout and password reset are recorded")
    void logoutAndPasswordReset() throws Exception {
        Person p = api.newPerson("aud-reset");
        JsonNode tokens = GroupsApi.data(api.call("POST", "/auth/login",
                Map.of("username", p.email(), "password", GroupsApi.PASSWORD), null));
        long logouts = count("event_type='LOGOUT'");
        assertThat(api.call("POST", "/auth/logout", Map.of("refreshToken", tokens.path("refreshToken").asText()), null)
                .statusCode()).isEqualTo(200);
        assertThat(count("event_type='LOGOUT'")).isEqualTo(logouts + 1);

        String reset = GroupsApi.data(api.call("POST", "/auth/password/forgot", Map.of("destination", p.email()), null))
                .path("devResetToken").asText();
        assertThat(api.call("POST", "/auth/password/reset",
                Map.of("resetToken", reset, "newPassword", "Another-Pass-9!"), null).statusCode()).isEqualTo(200);
        assertThat(count("event_type='PASSWORD_RESET' and outcome='SUCCESS' and user_id=?::uuid", p.id().toString()))
                .isEqualTo(1);
        // the token is single use: a second try fails and is recorded as a FAILURE without a user
        long failures = count("event_type='PASSWORD_RESET' and outcome='FAILURE'");
        assertThat(api.call("POST", "/auth/password/reset",
                Map.of("resetToken", reset, "newPassword", "Another-Pass-9!"), null).statusCode()).isEqualTo(400);
        assertThat(count("event_type='PASSWORD_RESET' and outcome='FAILURE'")).isEqualTo(failures + 1);
    }

    @Test
    @DisplayName("AUD-03 group join, role change, leave, member removal and delete are recorded with the group id")
    void groupEvents() throws Exception {
        Person owner = api.newPerson("aud-own");
        Person b = api.newPerson("aud-b");
        Person c = api.newPerson("aud-c");
        JsonNode g = api.createGroup(owner, "Audit family", "FAMILY");
        String gid = g.path("id").asText();
        api.addMember(owner, g, b, "EDITOR"); // join + role change
        api.addMember(owner, g, c, null); // join

        assertThat(count("event_type='GROUP_JOIN' and group_id=?::uuid", gid)).isEqualTo(2);
        assertThat(count("event_type='GROUP_ROLE_CHANGE' and group_id=?::uuid and user_id=?::uuid and target_user_id=?::uuid",
                gid, owner.id().toString(), b.id().toString())).isEqualTo(1);

        assertThat(api.post("/groups/" + gid + "/leave", null, b).statusCode()).isIn(200, 204);
        assertThat(count("event_type='GROUP_LEAVE' and group_id=?::uuid and user_id=?::uuid", gid, b.id().toString()))
                .isEqualTo(1);
        assertThat(api.delete("/groups/" + gid + "/members/" + c.id(), owner).statusCode()).isIn(200, 204);
        assertThat(count("event_type='GROUP_MEMBER_REMOVED' and group_id=?::uuid and target_user_id=?::uuid", gid,
                c.id().toString())).isEqualTo(1);
        assertThat(api.delete("/groups/" + gid, owner).statusCode()).isIn(200, 204);
        assertThat(count("event_type='GROUP_DELETE' and group_id=?::uuid and user_id=?::uuid", gid,
                owner.id().toString())).isEqualTo(1);
    }

    @Test
    @DisplayName("AUD-04 an audit write failure never breaks the request")
    void auditFailureIsSwallowed() throws Exception {
        Person p = api.newPerson("aud-fail");
        api.exec("alter table security_audit_event rename to security_audit_event_x");
        try {
            var ok = api.call("POST", "/auth/login", Map.of("username", p.email(), "password", GroupsApi.PASSWORD), null);
            assertThat(ok.statusCode()).isEqualTo(200);
        } finally {
            api.ctx.getBean(com.spenticals.audit.service.SecurityAuditService.class).awaitIdle();
            api.exec("alter table security_audit_event_x rename to security_audit_event");
        }
    }
}
