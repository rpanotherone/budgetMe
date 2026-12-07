package com.spenticals.infrastructure.notification.sms;

public class NoopSmsGateway implements SmsGateway {

    @Override
    public void send(String phoneNumber, String message) {
        throw new UnsupportedOperationException("SMS provider is disabled");
    }

    @Override
    public boolean enabled() {
        return false;
    }
}
