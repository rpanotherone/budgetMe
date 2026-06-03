package com.budgetme.users.dto;

import jakarta.validation.constraints.Size;

public record UpdateUserProfileRequest(
        @Size(max = 20) String phone,
        @Size(max = 100) String fullName,
        String avatarUrl,
        @Size(min = 3, max = 3) String preferredCurrency,
        @Size(max = 10) String locale
) {
}
