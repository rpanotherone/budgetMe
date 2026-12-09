package com.spenticals.recurring.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record RecurringRequest(
        @NotNull String type,
        @NotNull BigDecimal amount,
        @NotNull UUID categoryId,
        String description,
        @NotNull String frequency,
        @NotNull LocalDate startDate,
        LocalDate endDate) {
}
