package com.spenticals.users.dto;

import com.spenticals.common.validation.NoControlChars;
import jakarta.validation.constraints.Size;

public record UpdateUserProfileRequest(
        @Size(max = 64) @NoControlChars String phone,
        String fullName, // null = unchanged; otherwise validated by NameRules (service layer)
        @NoControlChars String avatarUrl,
        @Size(min = 3, max = 3) @NoControlChars String preferredCurrency,
        @Size(max = 10) @NoControlChars String locale
) {
}
