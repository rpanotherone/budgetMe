package com.spenticals.budgets.dto;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * One allocation row of the summary. {@code spentAmount} counts the expenses of the category and, for a top-level
 * category, of its sub-categories. {@code percentUsed} = spent / allocated * 100 (2 decimals).
 */
public record SummaryCategoryResponse(
        UUID allocationId,
        UUID categoryId,
        UUID parentCategoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        BigDecimal allocatedAmount,
        BigDecimal spentAmount,
        BigDecimal remainingAmount,
        BigDecimal percentUsed,
        int alertThresholdPct,
        BudgetStatus status
) {
}
