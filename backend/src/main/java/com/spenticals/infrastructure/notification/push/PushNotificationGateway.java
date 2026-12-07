package com.spenticals.infrastructure.notification.push;

public interface PushNotificationGateway {

    void send(String deviceToken, String title, String body);
}
