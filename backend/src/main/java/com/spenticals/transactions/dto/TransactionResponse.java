package com.spenticals.transactions.dto;

import com.spenticals.common.enums.TransactionType;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.UUID;

/**
 * One transaction. Category name, icon and colour are the EFFECTIVE values for the group (as in the Categories API).
 * {@code canModify} tells the caller whether PATCH/DELETE would be allowed (ADMIN, or EDITOR on their own row).
 * {@code receiptUrl}, {@code recurring} and {@code recurrenceRule} are reserved for later modules (null/false now).
 */
public record TransactionResponse(
        UUID id,
        UUID groupId,
        UUID planId,
        TransactionType type,
        BigDecimal amount,
        LocalDate txnDate,
        String description,
        UUID categoryId,
        UUID parentCategoryId,
        String categoryName,
        String categoryIcon,
        String categoryColor,
        CreatedByResponse createdBy,
        boolean canModify,
        long version,
        OffsetDateTime createdAt,
        OffsetDateTime updatedAt,
        String receiptUrl,
        boolean recurring,
        String recurrenceRule
) {
}
