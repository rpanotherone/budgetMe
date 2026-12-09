package com.spenticals.rules.dto;

import java.math.BigDecimal;
import java.util.UUID;

public record RuleResponse(UUID id, String kind, String keyword, UUID categoryId, String categoryName,
        String categoryType, BigDecimal amount) {
}
