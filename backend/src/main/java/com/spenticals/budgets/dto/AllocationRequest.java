package com.spenticals.budgets.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.UUID;

/** One entry of the bulk replace. */
public record AllocationRequest(
        @NotNull UUID categoryId,
        @NotNull BigDecimal amount,
        Integer alertThresholdPct
) {
}
