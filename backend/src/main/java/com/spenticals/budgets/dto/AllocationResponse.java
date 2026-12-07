package com.spenticals.budgets.dto;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * One allocation. {@code categoryName}, {@code categoryIcon}, {@code categoryColor} are the EFFECTIVE values for the
 * group (same logic as the Categories API). {@code alertThresholdPct} is the effective threshold (75, 80 or 90; a
 * stored null shows as the default 80).
 */
public record AllocationResponse(
        UUID id,
        UUID planId,
        UUID categoryId,
        UUID parentCategoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        boolean categoryArchived,
        boolean categoryHidden,
        BigDecimal amount,
        int alertThresholdPct
) {
}
