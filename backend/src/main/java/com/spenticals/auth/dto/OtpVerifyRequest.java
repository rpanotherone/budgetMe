package com.spenticals.auth.dto;

import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record OtpVerifyRequest(
        @NotBlank @Size(max = 254) @NoControlChars String destination,
        @NotBlank @Size(min = 4, max = 8) String otp
) {
}
