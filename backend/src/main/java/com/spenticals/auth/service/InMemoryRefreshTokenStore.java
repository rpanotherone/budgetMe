package com.spenticals.auth.service;

import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "spenticals.stores.type", havingValue = "memory")
public class InMemoryRefreshTokenStore implements RefreshTokenStore {

    private final SecureRandom secureRandom = new SecureRandom();
    private final ConcurrentMap<String, RefreshTokenSession> sessions = new ConcurrentHashMap<>();

    @Override
    public String create(UUID userId, Instant expiresAt) {
        byte[] bytes = new byte[48];
        secureRandom.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        sessions.put(token, new RefreshTokenSession(userId, expiresAt));
        return token;
    }

    @Override
    public Optional<RefreshTokenSession> consume(String refreshToken) {
        RefreshTokenSession session = sessions.remove(refreshToken);
        if (session == null || session.expiresAt().isBefore(Instant.now())) {
            return Optional.empty();
        }
        return Optional.of(session);
    }

    @Override
    public void revokeAllForUser(UUID userId) {
        sessions.values().removeIf(s -> s.userId().equals(userId));
    }

    @Override
    public void revoke(String refreshToken) {
        sessions.remove(refreshToken);
    }
}
