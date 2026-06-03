package com.budgetme.infrastructure.notification.email;

public class NoopEmailClient implements EmailClient {

    @Override
    public void send(String to, String subject, String body) {
        throw new UnsupportedOperationException("Email provider is disabled");
    }
}
