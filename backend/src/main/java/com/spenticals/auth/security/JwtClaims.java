package com.spenticals.auth.security;

import java.time.Instant;
import java.util.UUID;

public record JwtClaims(
        UUID userId,
        String email,
        Instant expiresAt
) {
}
