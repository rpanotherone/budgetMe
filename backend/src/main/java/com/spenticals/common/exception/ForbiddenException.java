package com.spenticals.common.exception;

/** HTTP 403: the caller is known to the resource (e.g. a group member) but its role is not enough. */
public class ForbiddenException extends RuntimeException {

    public ForbiddenException(String message) {
        super(message);
    }
}
