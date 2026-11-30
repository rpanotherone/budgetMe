package com.budgetme.budgets.service;

import com.budgetme.budgets.dto.BudgetStatus;
import com.budgetme.budgets.dto.SummaryCategoryResponse;
import com.budgetme.budgets.dto.SummaryResponse;
import com.budgetme.budgets.entity.BudgetAllocation;
import com.budgetme.budgets.repository.BudgetAllocationRepository;
import com.budgetme.budgets.repository.PlanSpendRepository;
import com.budgetme.budgets.validator.BudgetValidator;
import com.budgetme.categories.entity.Category;
import com.budgetme.categories.entity.CategoryGroupSetting;
import com.budgetme.categories.mapper.CategoryMapper;
import com.budgetme.categories.repository.CategoryGroupSettingRepository;
import com.budgetme.common.exception.ResourceNotFoundException;
import com.budgetme.groups.service.GroupAccessService;
import com.budgetme.plans.entity.Plan;
import com.budgetme.plans.mapper.PlanMapper;
import com.budgetme.plans.repository.PlanRepository;
import com.budgetme.plans.service.PlanServiceImpl;
import com.budgetme.plans.validator.PlanValidator;
import java.math.BigDecimal;
import java.security.Principal;
import java.time.Clock;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * The numbers of the Budget and Home screens. A summary runs a constant number of queries (user, membership, plan,
 * allocations with their categories, the group's category overrides, one spending aggregate), whatever the number of
 * allocations or transactions: the per-category figures are computed in memory from those result sets.
 */
@Service
public class BudgetSummaryServiceImpl implements BudgetSummaryService {

    public static final String NO_PLAN_MESSAGE = "No plan for this month";

    private final GroupAccessService accessService;
    private final PlanRepository planRepository;
    private final BudgetAllocationRepository allocationRepository;
    private final PlanSpendRepository spendRepository;
    private final CategoryGroupSettingRepository settingRepository;
    private final PlanValidator planValidator;
    private final PlanMapper planMapper;
    private final Clock clock;

    public BudgetSummaryServiceImpl(GroupAccessService accessService, PlanRepository planRepository,
            BudgetAllocationRepository allocationRepository, PlanSpendRepository spendRepository,
            CategoryGroupSettingRepository settingRepository, PlanValidator planValidator, PlanMapper planMapper,
            Clock clock) {
        this.accessService = accessService;
        this.planRepository = planRepository;
        this.allocationRepository = allocationRepository;
        this.spendRepository = spendRepository;
        this.settingRepository = settingRepository;
        this.planValidator = planValidator;
        this.planMapper = planMapper;
        this.clock = clock;
    }

    @Override
    @Transactional(readOnly = true)
    public SummaryResponse summary(Principal principal, UUID groupId, UUID planId) {
        accessService.requireMember(groupId, principal);
        Plan plan = planRepository.findInGroup(groupId, planId)
                .orElseThrow(() -> new ResourceNotFoundException(PlanServiceImpl.NOT_FOUND_MESSAGE));
        return build(groupId, plan);
    }

    @Override
    @Transactional(readOnly = true)
    public SummaryResponse current(Principal principal, UUID groupId, String month) {
        YearMonth ym = month == null || month.isBlank() ? YearMonth.now(clock) : planValidator.parseMonth(month);
        accessService.requireMember(groupId, principal);
        return summaryOfMonth(groupId, ym).orElseThrow(() -> new ResourceNotFoundException(NO_PLAN_MESSAGE));
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<SummaryResponse> summaryOfMonth(UUID groupId, YearMonth month) {
        return planRepository.findActiveByMonth(groupId, month.atDay(1)).map(plan -> build(groupId, plan));
    }

    private SummaryResponse build(UUID groupId, Plan plan) {
        List<BudgetAllocation> allocations = allocationRepository.findAllOfPlan(plan.getId());
        Map<UUID, CategoryGroupSetting> settings = new HashMap<>();
        for (CategoryGroupSetting s : settingRepository.findAllOfGroup(groupId)) {
            settings.put(s.getCategory().getId(), s);
        }
        // Spending: per category id, and rolled up per parent id (for allocations on a top-level category).
        Map<UUID, BigDecimal> byCategory = new HashMap<>();
        Map<UUID, BigDecimal> byParent = new HashMap<>();
        BigDecimal totalSpent = BigDecimal.ZERO;
        for (PlanSpendRepository.SpendRow row : spendRepository.spentByCategory(groupId, plan.getStartDate(),
                plan.getEndDate())) {
            totalSpent = totalSpent.add(row.getSpent());
            if (row.getCategoryId() != null) {
                byCategory.merge(row.getCategoryId(), row.getSpent(), BigDecimal::add);
            }
            if (row.getParentId() != null) {
                byParent.merge(row.getParentId(), row.getSpent(), BigDecimal::add);
            }
        }
        totalSpent = totalSpent.setScale(2);

        BigDecimal allocated = BigDecimal.ZERO.setScale(2);
        BigDecimal coveredSpent = BigDecimal.ZERO.setScale(2);
        List<SummaryCategoryResponse> rows = new ArrayList<>();
        for (BudgetAllocation a : allocations) {
            Category c = a.getCategory();
            CategoryGroupSetting s = settings.get(c.getId());
            BigDecimal spent = byCategory.getOrDefault(c.getId(), BigDecimal.ZERO);
            if (c.getParent() == null) {
                spent = spent.add(byParent.getOrDefault(c.getId(), BigDecimal.ZERO));
            }
            spent = spent.setScale(2);
            BigDecimal amount = a.getAllocatedAmount();
            int threshold = BudgetValidator.effectiveThreshold(a.getAlertThresholdPct());
            allocated = allocated.add(amount);
            coveredSpent = coveredSpent.add(spent);
            rows.add(new SummaryCategoryResponse(a.getId(), c.getId(),
                    c.getParent() == null ? null : c.getParent().getId(), CategoryMapper.effectiveName(c, s),
                    CategoryMapper.effectiveIcon(c, s), CategoryMapper.effectiveColor(c, s), amount, spent,
                    amount.subtract(spent), BudgetMath.percent(spent, amount), threshold,
                    BudgetMath.status(spent, amount, threshold)));
        }

        BigDecimal total = plan.getTotalAmount();
        BudgetStatus status = BudgetMath.status(totalSpent, total, BudgetValidator.DEFAULT_THRESHOLD);
        return new SummaryResponse(planMapper.toResponse(plan, allocations.size(), allocated), total, allocated,
                total.subtract(allocated), totalSpent, total.subtract(totalSpent), BudgetMath.percent(totalSpent, total),
                status, totalSpent.subtract(coveredSpent), rows);
    }

}
