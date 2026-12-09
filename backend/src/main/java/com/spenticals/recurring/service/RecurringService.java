package com.spenticals.recurring.service;

import com.spenticals.common.enums.MemberRole;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.recurring.dto.RecurringRequest;
import com.spenticals.recurring.dto.RecurringResponse;
import com.spenticals.recurring.dto.RecurringRunResponse;
import com.spenticals.recurring.service.Recurrence.Frequency;
import com.spenticals.transactions.validator.TransactionValidator;
import com.spenticals.users.service.CurrentUserService;
import java.security.Principal;
import java.sql.Date;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Repeating income and expenses. The server adds the entries that came due once a day ({@link RecurringJob}) and the
 * app asks it to catch up when it opens, so nothing depends on the phone having been on.
 *
 * <p>Running twice never duplicates: each rule row is locked while it is processed, {@code last_created} moves
 * forward in the same transaction as the new entries, and a unique index on (rule, day) refuses a repeat.
 */
@Service
public class RecurringService {

    private static final Logger log = LoggerFactory.getLogger(RecurringService.class);
    private static final String NOT_FOUND = "Recurring item not found";

    private record RuleRow(UUID id, UUID groupId, UUID userId, UUID categoryId, TransactionType type,
            java.math.BigDecimal amount, String description, Frequency frequency, LocalDate start, LocalDate end,
            LocalDate lastCreated, long version) {
    }

    private final CurrentUserService currentUserService;
    private final GroupAccessService accessService;
    private final TransactionValidator validator;
    private final JdbcTemplate jdbc;
    private final Clock clock;

    public RecurringService(CurrentUserService currentUserService, GroupAccessService accessService,
            TransactionValidator validator, JdbcTemplate jdbc, Clock clock) {
        this.currentUserService = currentUserService;
        this.accessService = accessService;
        this.validator = validator;
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<RecurringResponse> list(Principal principal, UUID groupId) {
        accessService.requireMember(groupId, principal);
        return jdbc.query(SELECT_RESPONSE + " where r.group_id = ? and r.deleted_at is null "
                + "order by r.start_date, r.id", (rs, i) -> response(rs), groupId);
    }

    @Transactional
    public RecurringResponse create(Principal principal, UUID groupId, RecurringRequest request) {
        GroupAccess access = accessService.requireRoleForUpdate(groupId,
                currentUserService.requireActiveUser(principal), MemberRole.EDITOR);
        TransactionType type = validator.parseType(request.type());
        var amount = validator.validateAmount(request.amount());
        String description = validator.normalizeDescription(request.description());
        Frequency frequency = parseFrequency(request.frequency());
        LocalDate start = request.startDate();
        if (start.isBefore(LocalDate.of(2000, 1, 1)) || start.isAfter(LocalDate.now(clock).plusYears(1))) {
            throw new BadRequestException("startDate must be between 2000-01-01 and one year from today");
        }
        if (request.endDate() != null && request.endDate().isBefore(start)) {
            throw new BadRequestException("endDate must not be before startDate");
        }
        requireUsableCategory(groupId, request.categoryId(), type);
        UUID id = UUID.randomUUID();
        jdbc.update("insert into recurring_rule (id, group_id, user_id, category_id, type, amount, description, "
                        + "frequency, start_date, end_date) values (?, ?, ?, ?, ?::txn_type, ?, ?, ?, ?, ?)",
                id, groupId, access.user().getId(), request.categoryId(), type.name(), amount, description,
                frequency.name(), Date.valueOf(start),
                request.endDate() == null ? null : Date.valueOf(request.endDate()));
        log.info("recurring.created groupId={} ruleId={} actorId={}", groupId, id, access.user().getId());
        return jdbc.queryForObject(SELECT_RESPONSE + " where r.id = ?", (rs, i) -> response(rs), id);
    }

    /** Stops the rule; entries it already made stay. An editor stops their own, an admin any. */
    @Transactional
    public void delete(Principal principal, UUID groupId, UUID ruleId) {
        GroupAccess access = accessService.requireRoleForUpdate(groupId,
                currentUserService.requireActiveUser(principal), MemberRole.EDITOR);
        List<UUID> owners = jdbc.queryForList("select user_id from recurring_rule where id = ? and group_id = ? "
                + "and deleted_at is null", UUID.class, ruleId, groupId);
        if (owners.isEmpty()) {
            throw new ResourceNotFoundException(NOT_FOUND);
        }
        if (access.role() != MemberRole.ADMIN && !owners.get(0).equals(access.user().getId())) {
            throw new com.spenticals.common.exception.ForbiddenException(
                    "Only an admin or the person who added it can stop this");
        }
        jdbc.update("update recurring_rule set deleted_at = now(), updated_at = now() where id = ?", ruleId);
    }

    /** Catch-up for one group, started by a member when the app opens. */
    @Transactional
    public RecurringRunResponse process(Principal principal, UUID groupId) {
        accessService.requireMember(groupId, principal);
        int created = 0;
        int skipped = 0;
        for (UUID id : jdbc.queryForList("select id from recurring_rule where group_id = ? and deleted_at is null "
                + "order by id", UUID.class, groupId)) {
            int made = processRule(id);
            if (made < 0) {
                skipped++;
            } else {
                created += made;
            }
        }
        return new RecurringRunResponse(created, skipped);
    }

    /** The daily job: every rule that may have something due. One rule failing never stops the others. */
    public RecurringRunResponse processAll() {
        LocalDate today = LocalDate.now(clock);
        int created = 0;
        int skipped = 0;
        for (UUID id : jdbc.queryForList("select id from recurring_rule where deleted_at is null "
                + "and start_date <= ? and (end_date is null or last_created is null or last_created < end_date)",
                UUID.class, Date.valueOf(today))) {
            try {
                int made = processRule(id);
                if (made < 0) {
                    skipped++;
                } else {
                    created += made;
                }
            } catch (RuntimeException e) {
                skipped++;
                log.warn("recurring.failed ruleId={} reason={}", id, e.toString());
            }
        }
        return new RecurringRunResponse(created, skipped);
    }

    /** Entries added, or -1 when the rule cannot run now (its category is archived or hidden). */
    @Transactional
    public int processRule(UUID ruleId) {
        List<RuleRow> found = jdbc.query("select id, group_id, user_id, category_id, type::text, amount, description, "
                + "frequency, start_date, end_date, last_created, version from recurring_rule "
                + "where id = ? and deleted_at is null for update", (rs, i) -> new RuleRow(
                        rs.getObject("id", UUID.class), rs.getObject("group_id", UUID.class),
                        rs.getObject("user_id", UUID.class), rs.getObject("category_id", UUID.class),
                        TransactionType.valueOf(rs.getString(5)), rs.getBigDecimal("amount"),
                        rs.getString("description"), Frequency.valueOf(rs.getString("frequency")),
                        rs.getDate("start_date").toLocalDate(),
                        rs.getDate("end_date") == null ? null : rs.getDate("end_date").toLocalDate(),
                        rs.getDate("last_created") == null ? null : rs.getDate("last_created").toLocalDate(),
                        rs.getLong("version")), ruleId);
        if (found.isEmpty()) {
            return 0;
        }
        RuleRow r = found.get(0);
        List<LocalDate> due = Recurrence.due(r.start(), r.frequency(), LocalDate.now(clock), r.lastCreated(),
                r.end());
        if (due.isEmpty()) {
            return 0;
        }
        try {
            requireUsableCategory(r.groupId(), r.categoryId(), r.type());
        } catch (RuntimeException unusable) {
            return -1;
        }
        Timestamp now = Timestamp.from(clock.instant());
        int made = 0;
        for (LocalDate day : due) {
            UUID plan = r.type() == TransactionType.EXPENSE ? activePlan(r.groupId(), YearMonth.from(day)) : null;
            made += jdbc.update("insert into transactions (id, group_id, plan_id, category_id, user_id, amount, "
                            + "type, txn_date, description, recurring_rule_id, created_at, updated_at) "
                            + "values (?, ?, ?, ?, ?, ?, ?::txn_type, ?, ?, ?, ?, ?) "
                            + "on conflict (recurring_rule_id, txn_date) where recurring_rule_id is not null "
                            + "do nothing",
                    UUID.randomUUID(), r.groupId(), plan, r.categoryId(), r.userId(), r.amount(), r.type().name(),
                    Date.valueOf(day), r.description(), r.id(), now, now);
        }
        jdbc.update("update recurring_rule set last_created = ?, version = version + 1, updated_at = now() "
                + "where id = ?", Date.valueOf(due.get(due.size() - 1)), r.id());
        return made;
    }

    // ---- helpers ---------------------------------------------------------------------------------------------

    private static final String SELECT_RESPONSE = "select r.id, r.type::text as type, r.amount, r.category_id, "
            + "c.name as category_name, r.description, r.frequency, r.start_date, r.end_date, r.last_created, "
            + "r.version from recurring_rule r join categories c on c.id = r.category_id";

    private static RecurringResponse response(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new RecurringResponse(rs.getObject("id", UUID.class), rs.getString("type"), rs.getBigDecimal("amount"),
                rs.getObject("category_id", UUID.class), rs.getString("category_name"), rs.getString("description"),
                rs.getString("frequency"), rs.getDate("start_date").toLocalDate(),
                rs.getDate("end_date") == null ? null : rs.getDate("end_date").toLocalDate(),
                rs.getDate("last_created") == null ? null : rs.getDate("last_created").toLocalDate(),
                rs.getLong("version"));
    }

    private static Frequency parseFrequency(String raw) {
        try {
            return Frequency.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException e) {
            throw new BadRequestException("frequency must be DAILY, WEEKLY, MONTHLY or YEARLY");
        }
    }

    /** The category belongs to the group (or is a default one), has the right type, is not archived or hidden. */
    private void requireUsableCategory(UUID groupId, UUID categoryId, TransactionType type) {
        var rows = jdbc.queryForList("select c.type::text as type, c.archived_at is not null as archived, "
                + "c.parent_id as parent_id from categories c where c.id = ? and (c.group_id is null or c.group_id = ?)",
                categoryId, groupId);
        if (rows.isEmpty()) {
            throw new ResourceNotFoundException("Category not found");
        }
        var c = rows.get(0);
        if (!type.name().equals(c.get("type"))) {
            throw new BadRequestException(type == TransactionType.EXPENSE
                    ? "An expense needs an EXPENSE category" : "An income needs an INCOME category");
        }
        if (Boolean.TRUE.equals(c.get("archived"))) {
            throw new ConflictException("This category is archived and cannot be used");
        }
        Long hidden = jdbc.queryForObject("select count(*) from category_group_settings where group_id = ? "
                + "and hidden and category_id in (?, ?)", Long.class, groupId, categoryId, c.get("parent_id"));
        if (hidden != null && hidden > 0) {
            throw new ConflictException("This category is hidden and cannot be used");
        }
    }

    private UUID activePlan(UUID groupId, YearMonth month) {
        return jdbc.queryForList("select id from plans where group_id = ? and start_date = ? "
                + "and period_type = 'MONTHLY' and archived_at is null", UUID.class, groupId,
                Date.valueOf(month.atDay(1))).stream().findFirst().orElse(null);
    }
}
