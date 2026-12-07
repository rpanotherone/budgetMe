package com.spenticals.common.exception;

import org.springframework.dao.DataIntegrityViolationException;

/** Maps a unique-constraint violation from the database to the friendly 409 used for the pre-checks. */
public final class DuplicateKeys {

    public static final String EMAIL_MESSAGE = "A user with this email already exists";
    public static final String PHONE_MESSAGE = "A user with this phone number already exists";

    private DuplicateKeys() {
    }

    public static ConflictException toConflict(DataIntegrityViolationException e) {
        String detail = String.valueOf(e.getMostSpecificCause().getMessage()).toLowerCase(java.util.Locale.ROOT);
        if (detail.contains("uq_users_phone")) {
            return new ConflictException(PHONE_MESSAGE);
        }
        if (detail.contains("uq_users_email") || detail.contains("email")) {
            return new ConflictException(EMAIL_MESSAGE);
        }
        return new ConflictException("A record with these details already exists");
    }
}
