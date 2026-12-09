package com.spenticals.recurring.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;

/**
 * Adds the entries that came due, once a day. Safe on several servers at once: the rows are locked and a unique index
 * refuses a repeat, so the worst a second run does is nothing.
 */
@Configuration
@EnableScheduling
public class RecurringJob {

    private static final Logger log = LoggerFactory.getLogger(RecurringJob.class);

    private final RecurringService service;
    private final boolean enabled;

    public RecurringJob(RecurringService service, @Value("${spenticals.recurring.job-enabled:true}") boolean enabled) {
        this.service = service;
        this.enabled = enabled;
    }

    @Scheduled(cron = "${spenticals.recurring.cron:0 10 1 * * *}")
    public void run() {
        if (!enabled) {
            return;
        }
        var result = service.processAll();
        log.info("recurring.job created={} skipped={}", result.created(), result.skipped());
    }
}
