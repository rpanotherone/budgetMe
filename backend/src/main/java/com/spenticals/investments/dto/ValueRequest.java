package com.spenticals.investments.dto;

import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;

public record ValueRequest(@NotNull BigDecimal currentValue) {
}
