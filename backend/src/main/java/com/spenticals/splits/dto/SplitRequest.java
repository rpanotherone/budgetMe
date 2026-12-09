package com.spenticals.splits.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public record SplitRequest(
        @NotNull String description,
        @NotNull BigDecimal amount,
        @NotNull LocalDate date,
        @NotNull UUID paidBy,
        @NotNull String mode,
        @NotEmpty @Size(max = 100) List<@NotNull @Valid Share> shares) {

    /** {@code value} is ignored for EQUAL, rupees for EXACT and a percentage for PERCENT. */
    public record Share(@NotNull UUID userId, BigDecimal value) {
    }
}
