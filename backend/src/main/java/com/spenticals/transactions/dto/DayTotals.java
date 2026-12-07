package com.spenticals.transactions.dto;

import java.math.BigDecimal;
import java.time.LocalDate;

/** The whole day's expense, income and net inside the current filters (also the part that is on another page). */
public record DayTotals(LocalDate date, BigDecimal expense, BigDecimal income, BigDecimal net) {
}
