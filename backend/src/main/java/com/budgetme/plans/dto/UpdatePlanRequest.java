package com.budgetme.plans.dto;

import com.budgetme.common.validation.MaxUtf8Bytes;
import com.budgetme.common.validation.NoControlChars;
import java.math.BigDecimal;

/** Absent or null fields stay unchanged. At least one must be given. */
public record UpdatePlanRequest(
        @NoControlChars @MaxUtf8Bytes(400) String name,
        BigDecimal totalAmount
) {
}
