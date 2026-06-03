package com.budgetme.auth.dto;

import jakarta.validation.constraints.NotBlank;

public record OtpSendRequest(
        @NotBlank String destination
) {
}
