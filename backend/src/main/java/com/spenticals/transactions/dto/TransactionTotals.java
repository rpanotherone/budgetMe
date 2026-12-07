package com.spenticals.transactions.dto;

import java.math.BigDecimal;

/** Sums over a set of transactions: {@code net = income - expense}. */
public record TransactionTotals(BigDecimal expense, BigDecimal income, BigDecimal net, long count) {

    public static TransactionTotals of(BigDecimal expense, BigDecimal income, long count) {
        BigDecimal e = expense.setScale(2);
        BigDecimal i = income.setScale(2);
        return new TransactionTotals(e, i, i.subtract(e), count);
    }
}
