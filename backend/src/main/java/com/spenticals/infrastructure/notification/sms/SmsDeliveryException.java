package com.spenticals.infrastructure.notification.sms;

/** The SMS provider could not accept the message (unreachable, all sender phones exhausted, rejected). HTTP 503. */
public class SmsDeliveryException extends RuntimeException {

    public SmsDeliveryException(String message) {
        super(message);
    }

    public SmsDeliveryException(String message, Throwable cause) {
        super(message, cause);
    }
}
