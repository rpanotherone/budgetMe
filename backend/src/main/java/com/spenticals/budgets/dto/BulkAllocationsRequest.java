package com.spenticals.budgets.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.List;

/**
 * Body of PUT /plans/{id}/allocations: the complete new set of allocations (an empty list clears them all).
 * {@code totalAmount} is optional; when given the total is changed in the same atomic write, so the wizard can save
 * the Details and Allocate steps together.
 */
public record BulkAllocationsRequest(
        @NotNull @Size(max = 200) List<@Valid @NotNull AllocationRequest> allocations,
        BigDecimal totalAmount
) {
}
