package com.spenticals.sync.service;

import com.spenticals.audit.service.SecurityAuditService;
import com.spenticals.budgets.validator.BudgetValidator;
import com.spenticals.categories.validator.CategoryValidator;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.sync.dto.ImportRequest;
import com.spenticals.sync.dto.ImportResponse;
import com.spenticals.transactions.validator.TransactionValidator;
import com.spenticals.users.service.CurrentUserService;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.security.Principal;
import java.sql.Date;
import java.sql.Timestamp;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Copies an offline profile into the account's PERSONAL group, in one transaction (all or nothing). It writes rows
 * directly because history may legitimately contain things the normal API would refuse to create today (an old expense
 * in a category archived since), while field rules still apply.
 *
 * <p>Safe to repeat: each row's server id is derived from the account and the phone's id, so uploading again (lost
 * reply, retry after more entries were added) updates the rows already there and adds only the new ones. Deriving it
 * from the account keeps the same phone data uploadable into two different accounts.
 *
 * <p>Merge rules when the account already has data: transactions are always added; a category with the same type,
 * parent and name is reused; the account's own plan wins for a month both have; existing category settings are kept.
 */
@Service
public class ProfileImportService {

    private record Existing(UUID id, TransactionType type) {
    }

    private final CurrentUserService currentUserService;
    private final CategoryValidator categoryValidator;
    private final PlanValidator planValidator;
    private final BudgetValidator budgetValidator;
    private final TransactionValidator transactionValidator;
    private final JdbcTemplate jdbc;
    private final Clock clock;
    private final SecurityAuditService audit;
    private final com.spenticals.loans.service.LoanService loanService;
    private final com.spenticals.investments.service.InvestmentService investmentService;
    private final com.spenticals.rules.service.RuleService ruleService;
    private final com.spenticals.receipts.service.ReceiptService receiptService;

    public ProfileImportService(CurrentUserService currentUserService, CategoryValidator categoryValidator,
            PlanValidator planValidator, BudgetValidator budgetValidator, TransactionValidator transactionValidator,
            JdbcTemplate jdbc, Clock clock, SecurityAuditService audit,
            com.spenticals.loans.service.LoanService loanService,
            com.spenticals.investments.service.InvestmentService investmentService,
            com.spenticals.rules.service.RuleService ruleService,
            com.spenticals.receipts.service.ReceiptService receiptService) {
        this.receiptService = receiptService;
        this.ruleService = ruleService;
        this.loanService = loanService;
        this.investmentService = investmentService;
        this.currentUserService = currentUserService;
        this.categoryValidator = categoryValidator;
        this.planValidator = planValidator;
        this.budgetValidator = budgetValidator;
        this.transactionValidator = transactionValidator;
        this.jdbc = jdbc;
        this.clock = clock;
        this.audit = audit;
    }

    @Transactional
    public ImportResponse importProfile(Principal principal, ImportRequest request) {
        UUID userId = currentUserService.requireActiveUser(principal).getId();
        // The group row lock also serialises two copies of the same upload arriving at once.
        UUID groupId = jdbc.queryForList("select id from groups where owner_id = ? and type = 'PERSONAL' "
                        + "and deleted_at is null for update", UUID.class, userId)
                .stream().findFirst()
                .orElseThrow(() -> new ResourceNotFoundException("Group not found"));

        // phone category id -> the account's category (default categories map to themselves)
        Map<UUID, Existing> categories = new HashMap<>();
        jdbc.query("select id, type::text from categories where group_id is null", rs -> {
            UUID id = rs.getObject(1, UUID.class);
            categories.put(id, new Existing(id, TransactionType.valueOf(rs.getString(2))));
        });

        int[] categoryCounts = importCategories(groupId, userId, request.categories(), categories);
        importSettings(groupId, request.categorySettings(), categories);
        int[] planCounts = importPlans(groupId, userId, request.plans(), categories);
        int transactions = importTransactions(groupId, userId, request.transactions(), categories);
        int recurring = importRecurring(groupId, userId, request.recurring(), categories);
        int loans = importLoans(groupId, userId, request.loans());
        int investments = 0;
        if (request.investments() != null) {
            for (ImportRequest.InvestmentItem item : request.investments()) {
                investmentService.insert(serverId(userId, item.id()), groupId, userId, item.investment());
                investments++;
            }
        }

        int rules = 0;
        if (request.rules() != null) {
            for (ImportRequest.RuleItem item : request.rules()) {
                var rule = item.rule();
                UUID category = rule.categoryId() == null ? null : require(categories, rule.categoryId()).id();
                ruleService.insert(serverId(userId, item.id()), groupId, userId, new com.spenticals.rules.dto.RuleRequest(
                        rule.kind(), rule.keyword(), category, rule.amount()));
                rules++;
            }
        }
        ImportResponse result = new ImportResponse(categoryCounts[0], categoryCounts[1], planCounts[0], planCounts[1],
                transactions, recurring, loans, investments, rules);
        audit.success(SecurityAuditService.PROFILE_IMPORT, userId, groupId, null, null);
        return result;
    }

    /** The photo of an uploaded transaction, sent on its own after the upload. {@code phoneId} is the phone's id. */
    @Transactional
    public void importReceipt(Principal principal, UUID phoneId, java.io.InputStream body) {
        UUID userId = currentUserService.requireActiveUser(principal).getId();
        UUID transactionId = serverId(userId, phoneId);
        Long found = jdbc.queryForObject("select count(*) from transactions t join groups g on g.id = t.group_id "
                + "where t.id = ? and g.owner_id = ? and g.type = 'PERSONAL' and t.deleted_at is null",
                Long.class, transactionId, userId);
        if (found == null || found == 0) {
            throw new ResourceNotFoundException("Transaction not found");
        }
        receiptService.store(transactionId, userId, com.spenticals.receipts.service.ReceiptService.read(body));
    }

    /** Returns {added, matched}. Parents are handled before their sub-categories. */
    private int[] importCategories(UUID groupId, UUID userId, List<ImportRequest.CategoryItem> items,
            Map<UUID, Existing> map) {
        int added = 0;
        int matched = 0;
        List<ImportRequest.CategoryItem> ordered = new ArrayList<>(items);
        ordered.sort((a, b) -> Boolean.compare(a.parentId() != null, b.parentId() != null));
        Set<UUID> subCategories = new HashSet<>();
        for (ImportRequest.CategoryItem item : ordered) {
            if (map.containsKey(item.id())) {
                continue; // a default category: the server already has it
            }
            TransactionType type = transactionValidator.parseType(item.type());
            String name = categoryValidator.normalizeName(item.name());
            String icon = item.icon() == null ? null : categoryValidator.validateIcon(item.icon());
            String color = item.color() == null ? null : categoryValidator.validateColor(item.color());
            UUID parentId = null;
            if (item.parentId() != null) {
                Existing parent = require(map, item.parentId());
                if (parent.type() != type || subCategories.contains(item.parentId())) {
                    throw new BadRequestException("A sub-category does not fit its parent: " + name);
                }
                parentId = parent.id();
                subCategories.add(item.id());
            }
            UUID ownId = serverId(userId, item.id());
            List<UUID> same = jdbc.queryForList("select id from categories where id = ? and group_id = ?",
                    UUID.class, ownId, groupId);
            if (same.isEmpty()) {
                same = jdbc.queryForList("select id from categories where (group_id is null or group_id = ?) "
                                + "and type = ?::txn_type and parent_id is not distinct from ?::uuid "
                                + "and lower(name) = lower(?) and archived_at is null limit 1",
                        UUID.class, groupId, type.name(), parentId, name);
            }
            UUID id;
            if (!same.isEmpty()) {
                id = same.get(0);
                matched++;
            } else {
                id = ownId;
                jdbc.update("insert into categories (id, group_id, parent_id, name, icon, color, is_system, type, "
                                + "sort_order, archived_at) values (?, ?, ?, ?, ?, ?, false, ?::txn_type, ?, ?)",
                        id, groupId, parentId, name, icon, color, type.name(), item.sortOrder(),
                        item.archived() ? now() : null);
                added++;
            }
            map.put(item.id(), new Existing(id, type));
        }
        return new int[] {added, matched};
    }

    private void importSettings(UUID groupId, List<ImportRequest.SettingItem> items, Map<UUID, Existing> map) {
        for (ImportRequest.SettingItem item : items) {
            UUID categoryId = require(map, item.categoryId()).id();
            String displayName = item.displayName() == null ? null
                    : categoryValidator.normalizeDisplayName(item.displayName());
            String icon = item.icon() == null ? null : categoryValidator.validateIcon(item.icon());
            String color = item.color() == null ? null : categoryValidator.validateColor(item.color());
            jdbc.update("insert into category_group_settings (group_id, category_id, display_name, icon, color, hidden) "
                    + "values (?, ?, ?, ?, ?, ?) on conflict (group_id, category_id) do nothing",
                    groupId, categoryId, displayName, icon, color, item.hidden());
        }
    }

    /** Returns {added, skipped}. */
    private int[] importPlans(UUID groupId, UUID userId, List<ImportRequest.PlanItem> items,
            Map<UUID, Existing> map) {
        int added = 0;
        int skipped = 0;
        for (ImportRequest.PlanItem item : items) {
            LocalDate start = item.startDate();
            if (start.getDayOfMonth() != 1) {
                throw new BadRequestException("A plan must start on the first day of a month");
            }
            YearMonth month = planValidator.validateMonth(start.getYear(), start.getMonthValue());
            UUID planId = serverId(userId, item.id());
            UUID current = activePlan(groupId, month);
            if (!item.archived() && current != null && !current.equals(planId)) {
                skipped++;
                continue;
            }
            BigDecimal total = planValidator.validateTotal(item.totalAmount());
            jdbc.update("insert into plans (id, group_id, name, currency, period_type, start_date, end_date, "
                            + "total_amount, archived_at) values (?, ?, ?, 'INR', 'MONTHLY', ?, ?, ?, ?) "
                            + "on conflict (id) do update set name = excluded.name, "
                            + "total_amount = excluded.total_amount, archived_at = excluded.archived_at",
                    planId, groupId, planValidator.normalizeName(item.name()), Date.valueOf(start),
                    Date.valueOf(month.atEndOfMonth()), total, item.archived() ? now() : null);
            jdbc.update("delete from budget_allocations where plan_id = ?", planId);
            BigDecimal allocated = BigDecimal.ZERO;
            Map<UUID, ImportRequest.AllocationItem> byCategory = new LinkedHashMap<>();
            for (ImportRequest.AllocationItem allocation : item.allocations()) {
                Existing category = require(map, allocation.categoryId());
                if (category.type() != TransactionType.EXPENSE || byCategory.put(category.id(), allocation) != null) {
                    throw new BadRequestException("A budget has an invalid or repeated category");
                }
            }
            for (Map.Entry<UUID, ImportRequest.AllocationItem> e : byCategory.entrySet()) {
                BigDecimal amount = budgetValidator.validateAmount(e.getValue().amount());
                allocated = allocated.add(amount);
                jdbc.update("insert into budget_allocations (id, plan_id, category_id, period_start, period_end, "
                                + "allocated_amount, alert_threshold_pct) values (?, ?, ?, ?, ?, ?, ?)",
                        UUID.randomUUID(), planId, e.getKey(), Date.valueOf(start), Date.valueOf(month.atEndOfMonth()),
                        amount, budgetValidator.validateThreshold(e.getValue().alertThresholdPct()));
            }
            if (allocated.compareTo(total) > 0) {
                throw new BadRequestException("A plan allocates more than its total");
            }
            added++;
        }
        return new int[] {added, skipped};
    }

    private int importTransactions(UUID groupId, UUID userId, List<ImportRequest.TransactionItem> items,
            Map<UUID, Existing> map) {
        // one day of slack: the phone's "today" may be ahead of the server's
        LocalDate today = LocalDate.now(clock).plusDays(1);
        Map<YearMonth, UUID> plans = new HashMap<>();
        List<Object[]> rows = new ArrayList<>(items.size());
        for (ImportRequest.TransactionItem item : items) {
            TransactionType type = transactionValidator.parseType(item.type());
            UUID categoryId = null;
            if (item.categoryId() != null) {
                Existing category = require(map, item.categoryId());
                if (category.type() != type) {
                    throw new BadRequestException("A transaction's category does not match its type");
                }
                categoryId = category.id();
            }
            LocalDate date = transactionValidator.validateDate(item.txnDate(), today);
            UUID planId = null;
            if (type == TransactionType.EXPENSE) {
                YearMonth month = YearMonth.from(date);
                if (!plans.containsKey(month)) {
                    plans.put(month, activePlan(groupId, month));
                }
                planId = plans.get(month);
            }
            Instant created = item.createdAt() == null ? clock.instant() : item.createdAt();
            rows.add(new Object[] {serverId(userId, item.id()), groupId, planId, categoryId, userId,
                    transactionValidator.validateAmount(item.amount()), type.name(), Date.valueOf(date),
                    transactionValidator.normalizeDescription(item.description()), Timestamp.from(created),
                    Timestamp.from(created)});
        }
        jdbc.batchUpdate("insert into transactions (id, group_id, plan_id, category_id, user_id, amount, type, "
                + "txn_date, description, created_at, updated_at) values (?, ?, ?, ?, ?, ?, ?::txn_type, ?, ?, ?, ?) "
                + "on conflict (id) do update set plan_id = excluded.plan_id, category_id = excluded.category_id, "
                + "amount = excluded.amount, type = excluded.type, txn_date = excluded.txn_date, "
                + "description = excluded.description, updated_at = excluded.updated_at",
                rows);
        return rows.size();
    }

    private int importRecurring(UUID groupId, UUID userId, List<ImportRequest.RecurringItem> items,
            Map<UUID, Existing> map) {
        if (items == null) {
            return 0;
        }
        for (ImportRequest.RecurringItem item : items) {
            TransactionType type = transactionValidator.parseType(item.type());
            Existing category = require(map, item.categoryId());
            if (category.type() != type) {
                throw new BadRequestException("A recurring item's category does not match its type");
            }
            com.spenticals.recurring.service.Recurrence.Frequency frequency;
            try {
                frequency = com.spenticals.recurring.service.Recurrence.Frequency.valueOf(item.frequency().trim().toUpperCase());
            } catch (IllegalArgumentException e) {
                throw new BadRequestException("A recurring item has an unknown frequency");
            }
            if (item.endDate() != null && item.endDate().isBefore(item.startDate())) {
                throw new BadRequestException("A recurring item ends before it starts");
            }
            // Re-uploading never moves "last created" backwards, so nothing is added twice.
            jdbc.update("insert into recurring_rule (id, group_id, user_id, category_id, type, amount, description, "
                            + "frequency, start_date, end_date, last_created) values (?, ?, ?, ?, ?::txn_type, ?, ?, ?, ?, ?, ?) "
                            + "on conflict (id) do update set amount = excluded.amount, description = excluded.description, "
                            + "end_date = excluded.end_date, "
                            + "last_created = greatest(recurring_rule.last_created, excluded.last_created)",
                    serverId(userId, item.id()), groupId, userId, category.id(), type.name(),
                    transactionValidator.validateAmount(item.amount()),
                    transactionValidator.normalizeDescription(item.description()), frequency.name(),
                    Date.valueOf(item.startDate()), item.endDate() == null ? null : Date.valueOf(item.endDate()),
                    item.lastCreated() == null ? null : Date.valueOf(item.lastCreated()));
        }
        return items.size();
    }

    private int importLoans(UUID groupId, UUID userId, List<ImportRequest.LoanItem> items) {
        if (items == null) {
            return 0;
        }
        for (ImportRequest.LoanItem item : items) {
            UUID loanId = serverId(userId, item.id());
            loanService.insert(loanId, groupId, userId, item.loan());
            if (item.payments() != null) {
                for (ImportRequest.PaymentItem payment : item.payments()) {
                    loanService.insertPayment(serverId(userId, payment.id()), loanId, payment.payment());
                }
            }
        }
        return items.size();
    }

    private UUID activePlan(UUID groupId, YearMonth month) {
        return jdbc.queryForList("select id from plans where group_id = ? and start_date = ? "
                        + "and period_type = 'MONTHLY' and archived_at is null", UUID.class,
                groupId, Date.valueOf(month.atDay(1))).stream().findFirst().orElse(null);
    }

    private static Existing require(Map<UUID, Existing> map, UUID id) {
        Existing found = map.get(id);
        if (found == null) {
            throw new BadRequestException("The upload refers to a category it does not contain");
        }
        return found;
    }

    private Timestamp now() {
        return Timestamp.from(clock.instant());
    }

    private static UUID serverId(UUID userId, UUID phoneId) {
        return UUID.nameUUIDFromBytes((userId + ":" + phoneId).getBytes(StandardCharsets.UTF_8));
    }
}
