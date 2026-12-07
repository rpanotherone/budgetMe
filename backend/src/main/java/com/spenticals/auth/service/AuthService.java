package com.spenticals.auth.service;

import com.spenticals.auth.dto.AuthTokenResponse;
import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.auth.dto.LoginRequest;
import com.spenticals.auth.dto.LogoutRequest;
import com.spenticals.auth.dto.OtpSendRequest;
import com.spenticals.auth.dto.OtpSendResponse;
import com.spenticals.auth.dto.OtpVerifyRequest;
import com.spenticals.auth.dto.OtpVerifyResponse;
import com.spenticals.auth.dto.PasswordResetResponse;
import com.spenticals.auth.dto.RefreshTokenRequest;
import com.spenticals.auth.dto.RegisterRequest;
import com.spenticals.auth.dto.ResetPasswordRequest;

public interface AuthService {

    AuthTokenResponse register(RegisterRequest request);

    /** Login from an unknown client address (the failed-login throttle then counts it under "unknown"). */
    default AuthTokenResponse login(LoginRequest request) {
        return login(request, "unknown");
    }

    AuthTokenResponse login(LoginRequest request, String clientIp);

    OtpSendResponse sendOtp(OtpSendRequest request);

    OtpVerifyResponse verifyOtp(OtpVerifyRequest request);

    PasswordResetResponse forgotPassword(ForgotPasswordRequest request);

    /** Verifies the emailed password-reset code and returns the single-use reset token. */
    com.spenticals.auth.dto.ResetTokenResponse verifyPasswordResetOtp(OtpVerifyRequest request);

    PasswordResetResponse resetPassword(ResetPasswordRequest request);

    AuthTokenResponse refreshToken(RefreshTokenRequest request);

    void logout(LogoutRequest request);
}
