package com.spenticals.infrastructure.notification.email;

/** The email provider could not accept the message (unreachable, timed out, rejected). Mapped to HTTP 503. */
public class EmailDeliveryException extends RuntimeException {

    public EmailDeliveryException(String message) {
        super(message);
    }

    public EmailDeliveryException(String message, Throwable cause) {
        super(message, cause);
    }
}
