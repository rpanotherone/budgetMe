package com.spenticals.rules.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.UUID;

public record RuleRequest(@NotNull String kind, String keyword, UUID categoryId, BigDecimal amount) {
}
