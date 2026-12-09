package com.spenticals.investments.dto;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record InvestmentResponse(UUID id, String name, String type, BigDecimal invested, BigDecimal currentValue,
        LocalDate startDate, LocalDate valueDate, String note) {
}
