package com.budgetme.auth.dto;

import com.budgetme.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record OtpVerifyRequest(
        @NotBlank @NoControlChars String destination,
        @NotBlank @Size(min = 4, max = 8) String otp
) {
}
