package com.spenticals.auth.service;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface RefreshTokenStore {

    String create(UUID userId, Instant expiresAt);

    Optional<RefreshTokenSession> consume(String refreshToken);

    void revoke(String refreshToken);

    /** Revokes every refresh session of the user (e.g. after a password reset). */
    void revokeAllForUser(UUID userId);
}
