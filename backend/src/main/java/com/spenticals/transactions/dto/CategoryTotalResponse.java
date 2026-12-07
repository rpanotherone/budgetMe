package com.spenticals.transactions.dto;

import com.spenticals.common.enums.TransactionType;
import java.math.BigDecimal;
import java.util.UUID;

/** Total of one stored category (not rolled up: use {@code parentCategoryId} to group children under parents). */
public record CategoryTotalResponse(
        TransactionType type,
        UUID categoryId,
        UUID parentCategoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        BigDecimal amount,
        long count
) {
}
