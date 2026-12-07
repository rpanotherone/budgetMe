package com.spenticals.auth.dto;

import com.spenticals.common.validation.MaxUtf8Bytes;
import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record RegisterRequest(
        @Email @NotBlank @NoControlChars String email,
        @Size(max = 64) @NoControlChars String phone,
        @NotBlank @Size(min = 8, message = "must be at least 8 characters") @MaxUtf8Bytes(72) String password,
        @NotBlank String fullName, // length and visible-character rules: NameRules (service layer)
        @Size(min = 3, max = 3) @NoControlChars String preferredCurrency,
        @Size(max = 10) @NoControlChars String locale
) {
}
