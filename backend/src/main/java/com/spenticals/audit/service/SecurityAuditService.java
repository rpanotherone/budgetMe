package com.spenticals.audit.service;

import jakarta.annotation.PreDestroy;
import java.util.UUID;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * Security audit trail (17-lite): one row per event in {@code security_audit_event} (V7). Stores the event type,
 * outcome, user ids, group id and client IP only: never an e-mail, phone, password, token or free text.
 *
 * <p>Events are written asynchronously by ONE background worker through a bounded queue. That keeps the request
 * path free of extra database work and, importantly, never needs a second pooled connection while the request holds
 * its own (a nested transaction would exhaust the pool under concurrent logins). A failed or dropped write (queue
 * full, database error) is logged by type only and never affects the request. The IP is captured on the request
 * thread. Callers pass what they know; unknown ids are {@code null}.
 */
@Component
public class SecurityAuditService {

    public static final String LOGIN = "LOGIN";
    public static final String LOGOUT = "LOGOUT";
    public static final String PASSWORD_RESET = "PASSWORD_RESET";
    public static final String GROUP_JOIN = "GROUP_JOIN";
    public static final String GROUP_LEAVE = "GROUP_LEAVE";
    public static final String GROUP_MEMBER_REMOVED = "GROUP_MEMBER_REMOVED";
    public static final String GROUP_ROLE_CHANGE = "GROUP_ROLE_CHANGE";
    public static final String GROUP_DELETE = "GROUP_DELETE";
    public static final String ACCOUNT_DELETE = "ACCOUNT_DELETE";
    public static final String PROFILE_IMPORT = "PROFILE_IMPORT";

    private static final Logger log = LoggerFactory.getLogger(SecurityAuditService.class);

    private final JdbcTemplate jdbc;
    private final ThreadPoolExecutor worker = new ThreadPoolExecutor(1, 1, 0L, TimeUnit.MILLISECONDS,
            new ArrayBlockingQueue<>(5000), r -> {
                Thread t = new Thread(r, "security-audit-writer");
                t.setDaemon(true);
                return t;
            });

    public SecurityAuditService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public void success(String eventType, UUID userId, UUID groupId, UUID targetUserId, String ip) {
        record(eventType, "SUCCESS", userId, groupId, targetUserId, ip);
    }

    public void failure(String eventType, UUID userId, String ip) {
        record(eventType, "FAILURE", userId, null, null, ip);
    }

    private void record(String eventType, String outcome, UUID userId, UUID groupId, UUID targetUserId, String ip) {
        String clientIp = clip(ip != null ? ip : requestIp());
        log.info("audit event={} outcome={} userId={} groupId={}", eventType, outcome, userId, groupId);
        try {
            worker.execute(() -> {
                try {
                    jdbc.update("insert into security_audit_event(event_type, outcome, user_id, group_id, "
                            + "target_user_id, ip_address) values (?, ?, ?, ?, ?, ?)",
                            eventType, outcome, userId, groupId, targetUserId, clientIp);
                } catch (RuntimeException e) {
                    log.error("Audit write failed for {} {}: {}", eventType, outcome, e.getClass().getSimpleName());
                }
            });
        } catch (RejectedExecutionException full) {
            log.error("Audit queue full or closed, event dropped: {} {}", eventType, outcome);
        }
    }

    /** Blocks until every event queued so far is written (single FIFO worker). For tests and orderly shutdown. */
    public void awaitIdle() throws Exception {
        worker.submit(() -> { }).get(10, TimeUnit.SECONDS);
    }

    @PreDestroy
    void drain() throws InterruptedException {
        worker.shutdown();
        worker.awaitTermination(10, TimeUnit.SECONDS);
    }

    /** Client IP of the current HTTP request ({@code getRemoteAddr()} only), or null outside a request. */
    private static String requestIp() {
        if (org.springframework.web.context.request.RequestContextHolder.getRequestAttributes()
                instanceof org.springframework.web.context.request.ServletRequestAttributes attrs) {
            return attrs.getRequest().getRemoteAddr();
        }
        return null;
    }

    private static String clip(String ip) {
        if (ip == null || ip.isBlank()) {
            return null;
        }
        return ip.length() > 45 ? ip.substring(0, 45) : ip;
    }
}
