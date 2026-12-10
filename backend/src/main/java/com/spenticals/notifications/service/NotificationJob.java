package com.spenticals.notifications.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;

/** Sends due push and e-mail notifications every 15 minutes (does nothing while neither channel is configured). */
@Configuration
@EnableScheduling
public class NotificationJob {

    private static final Logger log = LoggerFactory.getLogger(NotificationJob.class);

    private final NotificationDispatchService service;
    private final boolean enabled;

    public NotificationJob(NotificationDispatchService service,
            @Value("${spenticals.notifications.job-enabled:true}") boolean enabled) {
        this.service = service;
        this.enabled = enabled;
    }

    @Scheduled(cron = "${spenticals.notifications.cron:0 */15 * * * *}")
    public void run() {
        if (!enabled) {
            return;
        }
        int sent = service.dispatch();
        if (sent > 0) {
            log.info("notifications.job sent={}", sent);
        }
    }
}
