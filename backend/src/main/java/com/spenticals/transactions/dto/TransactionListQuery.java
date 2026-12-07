package com.spenticals.transactions.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

/** The raw query parameters of the list endpoint; all optional. The service validates them. */
public record TransactionListQuery(
        String type,
        UUID categoryId,
        LocalDate from,
        LocalDate to,
        String q,
        BigDecimal minAmount,
        BigDecimal maxAmount,
        UUID createdBy,
        Integer page,
        Integer size
) {
}
