package com.spenticals.home.dto;

import java.math.BigDecimal;

/** Live (not soft-deleted) transactions of the month: {@code net = income - expense} (negative when overspent). */
public record HomeTotals(BigDecimal income, BigDecimal expense, BigDecimal net) {
}
