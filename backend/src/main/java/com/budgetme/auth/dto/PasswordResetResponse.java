package com.budgetme.auth.dto;

public record PasswordResetResponse(
        boolean accepted,
        String devResetToken
) {
}
