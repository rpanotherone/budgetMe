package com.spenticals.loans.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record LoanResponse(UUID id, String direction, String name, BigDecimal principal, BigDecimal interestRate,
        BigDecimal emi, LocalDate startDate, LocalDate dueDate, String note, BigDecimal paid, BigDecimal outstanding,
        List<Payment> payments) {

    public record Payment(UUID id, BigDecimal amount, LocalDate paidOn, String note) {
    }
}
