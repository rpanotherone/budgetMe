package com.spenticals.plans.dto;

import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import java.math.BigDecimal;

/** Absent or null fields stay unchanged. At least one must be given. */
public record UpdatePlanRequest(
        @NoControlChars @MaxUtf8Bytes(400) String name,
        BigDecimal totalAmount
) {
}
