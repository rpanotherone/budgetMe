package com.budgetme.auth.dto;

public record OtpSendResponse(
        String destination,
        int expiresInSeconds,
        String devOtp
) {
}
