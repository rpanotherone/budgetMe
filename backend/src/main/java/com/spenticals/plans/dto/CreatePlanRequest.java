package com.spenticals.plans.dto;

import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;

/**
 * Creates the plan of one month. The server computes start and end date from {@code year} and {@code month}.
 * {@code totalAmount} is optional (default 0, or the previous plan's total when {@code copyFromPrevious} is true).
 * {@code periodType} and {@code currency} are optional and only accept MONTHLY and INR in the MVP (400 otherwise).
 */
public record CreatePlanRequest(
        @NotNull Integer year,
        @NotNull Integer month,
        BigDecimal totalAmount,
        @NoControlChars @MaxUtf8Bytes(400) String name, // optional; default "November 2026 budget"; NameRules
        @Size(max = 8) String currency,
        @Size(max = 16) String periodType,
        Boolean copyFromPrevious
) {
}
