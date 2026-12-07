package com.spenticals.auth.dto;

public record PasswordResetResponse(
        boolean accepted,
        String devResetToken,
        String devOtp
) {

    public PasswordResetResponse(boolean accepted, String devResetToken) {
        this(accepted, devResetToken, null);
    }
}
