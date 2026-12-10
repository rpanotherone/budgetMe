package com.spenticals.infrastructure.notification.push;

/** The device token no longer exists (app removed or token replaced): forget it. */
public class PushTokenInvalidException extends RuntimeException {

    public PushTokenInvalidException(String message) {
        super(message);
    }
}
