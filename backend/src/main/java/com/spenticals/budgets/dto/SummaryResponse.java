package com.spenticals.budgets.dto;

import com.spenticals.plans.dto.PlanResponse;
import java.math.BigDecimal;
import java.util.List;

/**
 * Plan summary. {@code spentAmount} is every EXPENSE transaction of the plan inside its period (also categories
 * without an allocation); {@code spentOutsideAllocations} is the part of it not covered by any allocation row.
 * {@code remainingAmount = totalAmount - spentAmount} (negative when over). {@code percentUsed} = spent / total * 100
 * (null when the total is 0); {@code status} uses the default threshold 80.
 */
public record SummaryResponse(
        PlanResponse plan,
        BigDecimal totalAmount,
        BigDecimal allocatedAmount,
        BigDecimal unallocatedAmount,
        BigDecimal spentAmount,
        BigDecimal remainingAmount,
        BigDecimal percentUsed,
        BudgetStatus status,
        BigDecimal spentOutsideAllocations,
        List<SummaryCategoryResponse> categories
) {
}
