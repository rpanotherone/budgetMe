package com.spenticals.auth.dto;

import java.time.Instant;

public record AuthTokenResponse(
        String accessToken,
        String refreshToken,
        String tokenType,
        Instant accessTokenExpiresAt
) {
}
