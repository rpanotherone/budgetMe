package com.budgetme.auth.dto;

import com.budgetme.common.validation.NotBlankUnicode;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record RegisterRequest(
        @Email @NotBlank String email,
        @Size(max = 20) String phone,
        @NotBlank @Size(min = 8, max = 100) String password,
        @NotBlank @NotBlankUnicode @Size(max = 100) String fullName,
        @Size(min = 3, max = 3) String preferredCurrency,
        @Size(max = 10) String locale
) {
}
