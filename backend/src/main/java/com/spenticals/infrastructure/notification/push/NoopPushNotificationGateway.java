package com.spenticals.infrastructure.notification.push;

public class NoopPushNotificationGateway implements PushNotificationGateway {

    @Override
    public void send(String deviceToken, String title, String body) {
        throw new UnsupportedOperationException("Push notification provider is disabled");
    }
}
