package com.budgetme.infrastructure.notification.email;

public interface EmailClient {

    void send(String to, String subject, String body);
}
