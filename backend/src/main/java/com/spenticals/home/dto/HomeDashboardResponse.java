package com.spenticals.home.dto;

import com.spenticals.transactions.dto.TransactionResponse;
import java.util.List;

/**
 * The Home screen in one read. {@code month} is {@code YYYY-MM}; {@code budget} is null when the month has no active
 * plan (then {@code alerts} is empty and top categories carry no allocation figures).
 */
public record HomeDashboardResponse(
        String month,
        HomeTotals totals,
        HomeBudget budget,
        List<HomeTopCategory> topCategories,
        List<TransactionResponse> recent,
        List<HomeAlert> alerts
) {
}
