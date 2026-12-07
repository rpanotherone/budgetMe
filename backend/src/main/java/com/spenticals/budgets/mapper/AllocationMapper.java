package com.spenticals.budgets.mapper;

import com.spenticals.budgets.dto.AllocationListResponse;
import com.spenticals.budgets.dto.AllocationResponse;
import com.spenticals.budgets.entity.BudgetAllocation;
import com.spenticals.budgets.validator.BudgetValidator;
import com.spenticals.categories.entity.Category;
import com.spenticals.categories.entity.CategoryGroupSetting;
import com.spenticals.categories.mapper.CategoryMapper;
import com.spenticals.plans.entity.Plan;
import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Allocation to response, with the category's effective name, icon and colour for the group (CategoryMapper). */
@Component
public class AllocationMapper {

    public AllocationResponse toResponse(BudgetAllocation a, Map<UUID, CategoryGroupSetting> settings) {
        Category c = a.getCategory();
        CategoryGroupSetting s = settings.get(c.getId());
        return new AllocationResponse(a.getId(), a.getPlan().getId(), c.getId(),
                c.getParent() == null ? null : c.getParent().getId(),
                CategoryMapper.effectiveName(c, s), CategoryMapper.effectiveIcon(c, s),
                CategoryMapper.effectiveColor(c, s), c.isArchived(), isHidden(c, settings), a.getAllocatedAmount(),
                BudgetValidator.effectiveThreshold(a.getAlertThresholdPct()));
    }

    /** A category is hidden for the group when its own setting says so or its parent is hidden. */
    public static boolean isHidden(Category c, Map<UUID, CategoryGroupSetting> settings) {
        if (CategoryMapper.isHidden(settings.get(c.getId()))) {
            return true;
        }
        return c.getParent() != null && CategoryMapper.isHidden(settings.get(c.getParent().getId()));
    }

    public AllocationListResponse toList(Plan plan, List<BudgetAllocation> allocations,
            Map<UUID, CategoryGroupSetting> settings) {
        BigDecimal allocated = allocations.stream().map(BudgetAllocation::getAllocatedAmount)
                .reduce(BigDecimal.ZERO.setScale(2), BigDecimal::add);
        return new AllocationListResponse(plan.getId(), plan.getTotalAmount(), allocated,
                plan.getTotalAmount().subtract(allocated),
                allocations.stream().map(a -> toResponse(a, settings)).toList());
    }
}
