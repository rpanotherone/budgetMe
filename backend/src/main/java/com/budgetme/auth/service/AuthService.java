package com.budgetme.auth.service;

import com.budgetme.auth.dto.AuthTokenResponse;
import com.budgetme.auth.dto.ForgotPasswordRequest;
import com.budgetme.auth.dto.LoginRequest;
import com.budgetme.auth.dto.LogoutRequest;
import com.budgetme.auth.dto.OtpSendRequest;
import com.budgetme.auth.dto.OtpSendResponse;
import com.budgetme.auth.dto.OtpVerifyRequest;
import com.budgetme.auth.dto.OtpVerifyResponse;
import com.budgetme.auth.dto.PasswordResetResponse;
import com.budgetme.auth.dto.RefreshTokenRequest;
import com.budgetme.auth.dto.RegisterRequest;
import com.budgetme.auth.dto.ResetPasswordRequest;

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
    com.budgetme.auth.dto.ResetTokenResponse verifyPasswordResetOtp(OtpVerifyRequest request);

    PasswordResetResponse resetPassword(ResetPasswordRequest request);

    AuthTokenResponse refreshToken(RefreshTokenRequest request);

    void logout(LogoutRequest request);
}
