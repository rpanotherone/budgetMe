package com.spenticals.transactions.dto;

import java.util.List;

/**
 * One page of the filtered list. {@code totals} cover the WHOLE filtered set (not only this page); {@code dayTotals}
 * has one entry per date that appears on this page, with that date's full totals inside the filters.
 */
public record TransactionPageResponse(
        List<TransactionResponse> items,
        int page,
        int size,
        long totalCount,
        int totalPages,
        boolean hasNext,
        TransactionTotals totals,
        List<DayTotals> dayTotals
) {
}
