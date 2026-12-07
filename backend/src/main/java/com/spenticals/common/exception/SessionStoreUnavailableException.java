package com.spenticals.common.exception;

/** The session/OTP store cannot serve the request (unreachable, or its data is in an unexpected state): HTTP 503. */
public class SessionStoreUnavailableException extends RuntimeException {

    public SessionStoreUnavailableException(String message) {
        super(message);
    }
}
