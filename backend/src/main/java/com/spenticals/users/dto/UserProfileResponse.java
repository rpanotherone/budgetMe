package com.spenticals.users.dto;

import com.spenticals.common.enums.UserStatus;
import java.util.UUID;

public record UserProfileResponse(
        UUID id,
        String email,
        String phone,
        String fullName,
        String avatarUrl,
        UserStatus status,
        boolean emailVerified,
        String preferredCurrency,
        String locale
) {
}
