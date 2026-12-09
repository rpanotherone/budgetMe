package com.spenticals.loans.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;

public record PaymentRequest(@NotNull BigDecimal amount, @NotNull LocalDate paidOn, String note) {
}
