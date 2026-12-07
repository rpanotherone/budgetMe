package com.spenticals.plans.repository;

import java.math.BigDecimal;
import java.util.UUID;

/** Number and total of the allocations of one plan. */
public record PlanAllocationTotals(UUID planId, long count, BigDecimal total) {
}
