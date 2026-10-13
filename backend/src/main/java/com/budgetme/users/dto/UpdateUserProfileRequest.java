package com.budgetme.users.dto;

import com.budgetme.common.validation.NotBlankUnicode;
import jakarta.validation.constraints.Size;

public record UpdateUserProfileRequest(
        @Size(max = 20) String phone,
        @Size(max = 100) @NotBlankUnicode String fullName, // limit checked on the submitted text, before trimming
        String avatarUrl,
        @Size(min = 3, max = 3) String preferredCurrency,
        @Size(max = 10) String locale
) {
}
