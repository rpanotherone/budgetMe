package com.budgetme.auth.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record OtpVerifyRequest(
        @NotBlank String destination,
        @NotBlank @Size(min = 4, max = 8) String otp
) {
}
