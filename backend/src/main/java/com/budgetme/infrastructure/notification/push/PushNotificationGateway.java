package com.budgetme.infrastructure.notification.push;

public interface PushNotificationGateway {

    void send(String deviceToken, String title, String body);
}
