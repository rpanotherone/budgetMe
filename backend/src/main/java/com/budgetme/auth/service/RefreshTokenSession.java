package com.budgetme.auth.service;

import java.time.Instant;
import java.util.UUID;

public record RefreshTokenSession(
        UUID userId,
        String email,
        Instant expiresAt
) {
}
