package com.spenticals.audit.service;

import java.sql.Timestamp;
import java.time.Clock;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Deletes security audit rows (which hold an IP address) once they are older than the retention period.
 * {@code spenticals.audit.retention-days}: 365 by default, 0 keeps them for ever.
 */
@Component
public class AuditRetentionJob {

    private static final Logger log = LoggerFactory.getLogger(AuditRetentionJob.class);

    private final JdbcTemplate jdbc;
    private final Clock clock;
    private final int days;

    public AuditRetentionJob(JdbcTemplate jdbc, Clock clock,
            @Value("${spenticals.audit.retention-days:365}") int days) {
        this.jdbc = jdbc;
        this.clock = clock;
        this.days = days;
    }

    /** Returns how many rows went. Safe to run on several instances at once. */
    @Scheduled(cron = "${spenticals.audit.retention-cron:0 40 1 * * *}")
    public int purge() {
        if (days <= 0) {
            return 0;
        }
        int removed = jdbc.update("delete from security_audit_event where created_at < ?",
                Timestamp.from(clock.instant().minus(Duration.ofDays(days))));
        if (removed > 0) {
            log.info("audit.retention.purged rows={} olderThanDays={}", removed, days);
        }
        return removed;
    }
}
