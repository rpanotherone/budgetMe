package com.spenticals.auth.dto;

public record OtpSendResponse(
        String destination,
        int expiresInSeconds,
        String devOtp
) {
}
