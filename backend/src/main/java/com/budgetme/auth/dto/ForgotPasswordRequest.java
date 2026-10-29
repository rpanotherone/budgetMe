package com.budgetme.auth.dto;

import com.budgetme.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;

public record ForgotPasswordRequest(
        @NotBlank @NoControlChars String destination
) {
}
