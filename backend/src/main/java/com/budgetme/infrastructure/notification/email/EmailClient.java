package com.budgetme.infrastructure.notification.email;

public interface EmailClient {

    /** Delivers a plain-text email. @throws EmailDeliveryException if it could not be handed to the provider. */
    void send(String to, String subject, String body);

    /** False for the disabled (no-op) provider, so callers can skip sending instead of failing. */
    default boolean enabled() {
        return true;
    }
}
