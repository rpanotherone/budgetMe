package com.spenticals.home.dto;

import com.spenticals.budgets.dto.BudgetStatus;
import java.math.BigDecimal;
import java.util.UUID;

/**
 * One of the top expense categories of the month, sub-categories rolled up into their parent. {@code allocatedAmount},
 * {@code percentUsed}, {@code alertThresholdPct} and {@code status} are null unless this (top-level) category has an
 * allocation in the month's plan.
 */
public record HomeTopCategory(
        UUID categoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        BigDecimal spentAmount,
        BigDecimal allocatedAmount,
        BigDecimal percentUsed,
        Integer alertThresholdPct,
        BudgetStatus status
) {
}
