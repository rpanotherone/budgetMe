package com.budgetme.auth.dto;

import com.budgetme.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ForgotPasswordRequest(
        @NotBlank @Size(max = 254) @NoControlChars String destination
) {
}
