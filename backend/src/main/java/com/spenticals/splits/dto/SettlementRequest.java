package com.spenticals.splits.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record SettlementRequest(@NotNull UUID fromUser, @NotNull UUID toUser, @NotNull BigDecimal amount,
        @NotNull LocalDate date) {
}
