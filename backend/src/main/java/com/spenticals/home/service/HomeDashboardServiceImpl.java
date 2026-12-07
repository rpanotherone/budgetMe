package com.spenticals.home.service;

import com.spenticals.budgets.dto.BudgetStatus;
import com.spenticals.budgets.dto.SummaryCategoryResponse;
import com.spenticals.budgets.dto.SummaryResponse;
import com.spenticals.budgets.repository.PlanSpendRepository;
import com.spenticals.budgets.service.BudgetSummaryService;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.categories.service.CategoryScopeLoader;
import com.spenticals.categories.service.CategoryScopeLoader.Scope;
import com.spenticals.common.enums.TransactionType;
import com.spenticals.groups.service.GroupAccess;
import com.spenticals.groups.service.GroupAccessService;
import com.spenticals.home.dto.HomeAlert;
import com.spenticals.home.dto.HomeBudget;
import com.spenticals.home.dto.HomeDashboardResponse;
import com.spenticals.home.dto.HomeTopCategory;
import com.spenticals.home.dto.HomeTotals;
import com.spenticals.plans.validator.PlanValidator;
import com.spenticals.transactions.dto.TransactionResponse;
import com.spenticals.transactions.mapper.TransactionMapper;
import com.spenticals.transactions.repository.TransactionQueries;
import com.spenticals.transactions.repository.TransactionQueries.Filter;
import com.spenticals.transactions.repository.TransactionQueries.TypeTotal;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.YearMonth;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Builds the Home dashboard from existing pieces, without repeating their logic: the budget block and the alerts come
 * from {@link BudgetSummaryService#summaryOfMonth} (spend by group, month and category, exactly as Plans), the totals
 * and the recent list from {@link TransactionQueries} (live rows only). A constant number of statements whatever the
 * data: user, membership, category scope (2), plan, allocations, category overrides, two spend aggregates, totals,
 * recent page.
 */
@Service
public class HomeDashboardServiceImpl implements HomeDashboardService {

    public static final int TOP_CATEGORIES = 5;
    public static final int RECENT = 5;

    private final GroupAccessService accessService;
    private final BudgetSummaryService summaryService;
    private final PlanSpendRepository spendRepository;
    private final TransactionQueries queries;
    private final CategoryScopeLoader scopeLoader;
    private final TransactionMapper transactionMapper;
    private final PlanValidator planValidator;
    private final Clock clock;

    public HomeDashboardServiceImpl(GroupAccessService accessService, BudgetSummaryService summaryService,
            PlanSpendRepository spendRepository, TransactionQueries queries, CategoryScopeLoader scopeLoader,
            TransactionMapper transactionMapper, PlanValidator planValidator, Clock clock) {
        this.accessService = accessService;
        this.summaryService = summaryService;
        this.spendRepository = spendRepository;
        this.queries = queries;
        this.scopeLoader = scopeLoader;
        this.transactionMapper = transactionMapper;
        this.planValidator = planValidator;
        this.clock = clock;
    }

    @Override
    @Transactional(readOnly = true)
    public HomeDashboardResponse dashboard(Principal principal, UUID groupId, String month) {
        YearMonth ym = month == null || month.isBlank() ? YearMonth.now(clock) : planValidator.parseMonth(month);
        GroupAccess access = accessService.requireMember(groupId, principal);
        Scope scope = scopeLoader.load(groupId);

        Optional<SummaryResponse> summary = summaryService.summaryOfMonth(groupId, ym);
        Map<UUID, SummaryCategoryResponse> allocated = new HashMap<>();
        summary.ifPresent(s -> s.categories().forEach(r -> allocated.put(r.categoryId(), r)));

        HomeBudget budget = summary.map(s -> new HomeBudget(s.plan().id(), s.plan().name(), s.totalAmount(),
                s.spentAmount(), s.remainingAmount(), s.percentUsed(), s.status())).orElse(null);
        List<HomeAlert> alerts = summary.map(s -> s.categories().stream()
                .filter(r -> r.status() != BudgetStatus.OK)
                .sorted(Comparator.comparing((SummaryCategoryResponse r) -> r.status() != BudgetStatus.OVER)
                        .thenComparing(SummaryCategoryResponse::percentUsed, Comparator.reverseOrder())
                        .thenComparing(SummaryCategoryResponse::categoryName, String.CASE_INSENSITIVE_ORDER))
                .map(r -> new HomeAlert(r.categoryId(), r.categoryName(), r.categoryIcon(), r.categoryColor(),
                        r.spentAmount(), r.allocatedAmount(), r.percentUsed(), r.alertThresholdPct(), r.status()))
                .toList()).orElse(List.of());

        BigDecimal income = BigDecimal.ZERO;
        BigDecimal expense = BigDecimal.ZERO;
        for (TypeTotal t : queries.totals(Filter.ofRange(groupId, ym.atDay(1), ym.atEndOfMonth()))) {
            if (t.type() == TransactionType.EXPENSE) {
                expense = expense.add(t.amount());
            } else {
                income = income.add(t.amount());
            }
        }
        income = income.setScale(2);
        expense = expense.setScale(2);

        List<TransactionResponse> recent = queries.page(Filter.ofRange(groupId, null, null), 0, RECENT).stream()
                .map(t -> transactionMapper.toResponse(t, scope, access.role(), access.user().getId())).toList();

        return new HomeDashboardResponse(ym.toString(), new HomeTotals(income, expense, income.subtract(expense)), budget,
                topCategories(groupId, ym, scope, allocated), recent, alerts);
    }

    /** Expense per top-level category (children rolled into their parent), biggest first; uncategorised rows skipped. */
    private List<HomeTopCategory> topCategories(UUID groupId, YearMonth ym, Scope scope,
            Map<UUID, SummaryCategoryResponse> allocated) {
        Map<UUID, BigDecimal> byRoot = new HashMap<>();
        for (PlanSpendRepository.SpendRow row : spendRepository.spentByCategory(groupId, ym.atDay(1),
                ym.atEndOfMonth())) {
            if (row.getCategoryId() == null) {
                continue;
            }
            UUID root = row.getParentId() != null ? row.getParentId() : row.getCategoryId();
            byRoot.merge(root, row.getSpent(), BigDecimal::add);
        }
        return byRoot.entrySet().stream()
                .sorted(Map.Entry.<UUID, BigDecimal>comparingByValue().reversed()
                        .thenComparing(e -> e.getKey().toString()))
                .limit(TOP_CATEGORIES)
                .map(e -> {
                    Category c = scope.byId().get(e.getKey());
                    CategoryGroupSetting s = c == null ? null : scope.settings().get(c.getId());
                    SummaryCategoryResponse a = allocated.get(e.getKey());
                    return new HomeTopCategory(e.getKey(),
                            c == null ? TransactionMapper.UNCATEGORISED : CategoryMapper.effectiveName(c, s),
                            c == null ? null : CategoryMapper.effectiveIcon(c, s),
                            c == null ? null : CategoryMapper.effectiveColor(c, s), e.getValue().setScale(2),
                            a == null ? null : a.allocatedAmount(), a == null ? null : a.percentUsed(),
                            a == null ? null : a.alertThresholdPct(), a == null ? null : a.status());
                }).toList();
    }
}
