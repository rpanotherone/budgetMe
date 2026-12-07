package com.spenticals.infrastructure.notification.sms;

public interface SmsGateway {

    void send(String phoneNumber, String message);

    /** False for the disabled (Noop) provider: callers skip SMS instead of failing. */
    default boolean enabled() {
        return true;
    }
}
