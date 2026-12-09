package com.spenticals.investments.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;

public record InvestmentRequest(@NotNull String name, @NotNull String type, @NotNull BigDecimal invested,
        BigDecimal currentValue, @NotNull LocalDate startDate, String note) {
}
