package com.budgetme.auth.service;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface RefreshTokenStore {

    String create(UUID userId, String email, Instant expiresAt);

    Optional<RefreshTokenSession> consume(String refreshToken);

    void revoke(String refreshToken);
}
