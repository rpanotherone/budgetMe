package com.spenticals.plans;

import static org.assertj.core.api.Assertions.assertThat;

import com.spenticals.audit.service.AuditRetentionJob;
import org.junit.jupiter.api.Test;

class AuditRetentionE2ETest {

    @Test
    void onlyRowsPastTheRetentionPeriodAreRemoved() throws Exception {
        try (PlansApi api = PlansApi.start("--spenticals.recurring.job-enabled=false",
                "--spenticals.audit.retention-days=30")) {
            api.exec("delete from security_audit_event");
            for (int age : new int[] {1, 29, 31, 400}) {
                api.exec("insert into security_audit_event (event_type, outcome, created_at) "
                        + "values ('LOGIN', 'SUCCESS', now() - interval '" + age + " days')");
            }
            assertThat(api.ctx.getBean(AuditRetentionJob.class).purge()).isEqualTo(2);
            assertThat(api.scalar("select count(*) from security_audit_event")).isEqualTo(2L);
        }
    }
}
