package com.spenticals.home.dto;

import com.spenticals.budgets.dto.BudgetStatus;
import java.math.BigDecimal;
import java.util.UUID;

/** The plan-level figures of the month's plan, as in the Plans summary ({@code percentUsed} is null when the total is 0). */
public record HomeBudget(
        UUID planId,
        String planName,
        BigDecimal totalAmount,
        BigDecimal spentAmount,
        BigDecimal remainingAmount,
        BigDecimal percentUsed,
        BudgetStatus status
) {
}
