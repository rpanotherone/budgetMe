package com.spenticals.auth.dto;

public record OtpVerifyResponse(
        boolean verified,
        String verificationToken,
        AuthTokenResponse tokens
) {
}
