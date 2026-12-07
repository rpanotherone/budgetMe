package com.spenticals.home.dto;

import com.spenticals.budgets.dto.BudgetStatus;
import java.math.BigDecimal;
import java.util.UUID;

/** An allocation of the month's plan that is NEARING its threshold or OVER its amount. */
public record HomeAlert(
        UUID categoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        BigDecimal spentAmount,
        BigDecimal allocatedAmount,
        BigDecimal percentUsed,
        int alertThresholdPct,
        BudgetStatus status
) {
}
