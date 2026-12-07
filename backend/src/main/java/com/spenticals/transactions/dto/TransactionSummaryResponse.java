package com.spenticals.transactions.dto;

import java.time.LocalDate;
import java.util.List;

/** Totals by type and by category for an inclusive date range. Categories: expense first, largest amount first. */
public record TransactionSummaryResponse(
        LocalDate from,
        LocalDate to,
        TransactionTotals totals,
        List<CategoryTotalResponse> categories
) {
}
