package com.spenticals.budgets.dto;

import jakarta.validation.constraints.NotNull;

/** Body of PATCH /plans/{id}/allocations/{categoryId}: 75, 80 or 90 (send 80 to go back to the default). */
public record PatchThresholdRequest(@NotNull Integer alertThresholdPct) {
}
