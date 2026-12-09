package com.spenticals.loans.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;

public record LoanRequest(
        @NotNull String direction,
        @NotNull String name,
        @NotNull BigDecimal principal,
        BigDecimal interestRate,
        BigDecimal emi,
        @NotNull LocalDate startDate,
        LocalDate dueDate,
        String note) {
}
