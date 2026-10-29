package com.budgetme.auth.dto;

import com.budgetme.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;

public record OtpSendRequest(
        @NotBlank @NoControlChars String destination
) {
}
