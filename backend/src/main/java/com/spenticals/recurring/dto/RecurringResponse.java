package com.spenticals.recurring.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record RecurringResponse(UUID id, String type, BigDecimal amount, UUID categoryId, String categoryName,
        String description, String frequency, LocalDate startDate, LocalDate endDate, LocalDate lastCreated,
        long version) {
}
