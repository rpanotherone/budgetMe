package com.spenticals.budgets.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

/** Body of PUT /plans/{id}/allocations/{categoryId}: creates or replaces the allocation of that category. */
public record PutAllocationRequest(
        @NotNull BigDecimal amount, // > 0, at most 2 decimals, at most 1 crore (validator)
        Integer alertThresholdPct // 75, 80 or 90; null = default 80
) {
}
