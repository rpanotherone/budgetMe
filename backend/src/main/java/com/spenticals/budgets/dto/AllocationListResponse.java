package com.spenticals.budgets.dto;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** The allocations of a plan, largest first, with the plan envelope so a screen can show "unallocated". */
public record AllocationListResponse(
        UUID planId,
        BigDecimal totalAmount,
        BigDecimal allocatedAmount,
        BigDecimal unallocatedAmount,
        List<AllocationResponse> allocations
) {
}
