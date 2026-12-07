package com.spenticals.infrastructure.notification.email;

public interface EmailClient {

    /** Delivers an email with a plain-text part and an HTML part (providers without HTML support send the text). */
    default void send(String to, String subject, String text, String html) {
        send(to, subject, text);
    }

    /** Delivers a plain-text email. @throws EmailDeliveryException if it could not be handed to the provider. */
    void send(String to, String subject, String body);

    /** False for the disabled (no-op) provider, so callers can skip sending instead of failing. */
    default boolean enabled() {
        return true;
    }
}
