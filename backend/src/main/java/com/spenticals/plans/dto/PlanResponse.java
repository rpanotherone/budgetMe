package com.spenticals.plans.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

/**
 * One plan. {@code unallocatedAmount = totalAmount - allocatedAmount}. {@code period} is {@code YYYY-MM}.
 * {@code copiedAllocations} / {@code skippedAllocations} are only present on the response of a create with
 * {@code copyFromPrevious}.
 */
public record PlanResponse(
        UUID id,
        UUID groupId,
        String name,
        String currency,
        String periodType,
        String period,
        int year,
        int month,
        LocalDate startDate,
        LocalDate endDate,
        BigDecimal totalAmount,
        BigDecimal allocatedAmount,
        BigDecimal unallocatedAmount,
        int allocationCount,
        boolean archived,
        @JsonInclude(JsonInclude.Include.NON_NULL) Integer copiedAllocations,
        @JsonInclude(JsonInclude.Include.NON_NULL) Integer skippedAllocations
) {
}
