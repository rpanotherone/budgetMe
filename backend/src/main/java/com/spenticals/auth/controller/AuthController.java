package com.spenticals.auth.controller;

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
import com.spenticals.auth.service.AuthService;
import com.spenticals.common.web.ApiResponse;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    public ResponseEntity<ApiResponse<AuthTokenResponse>> register(@Valid @RequestBody RegisterRequest request) {
        AuthTokenResponse response = authService.register(request);
        return ResponseEntity
                .status(HttpStatus.CREATED)
                .body(ApiResponse.success("User registered successfully", response));
    }

    @PostMapping("/login")
    public ResponseEntity<ApiResponse<AuthTokenResponse>> login(@Valid @RequestBody LoginRequest request,
            HttpServletRequest http) {
        // getRemoteAddr only: forwarded headers count only if server.forward-headers-strategy is configured
        return ResponseEntity.ok(ApiResponse.success("Login successful", authService.login(request, http.getRemoteAddr())));
    }

    @PostMapping("/otp/send")
    public ResponseEntity<ApiResponse<OtpSendResponse>> sendOtp(@Valid @RequestBody OtpSendRequest request) {
        return ResponseEntity.ok(ApiResponse.success("OTP sent successfully", authService.sendOtp(request)));
    }

    @PostMapping("/otp/verify")
    public ResponseEntity<ApiResponse<OtpVerifyResponse>> verifyOtp(@Valid @RequestBody OtpVerifyRequest request) {
        return ResponseEntity.ok(ApiResponse.success("OTP verified successfully", authService.verifyOtp(request)));
    }

    @PostMapping("/password/forgot")
    public ResponseEntity<ApiResponse<PasswordResetResponse>> forgotPassword(
            @Valid @RequestBody ForgotPasswordRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Password reset request accepted",
                authService.forgotPassword(request)));
    }

    @PostMapping("/password/forgot/verify")
    public ResponseEntity<ApiResponse<com.spenticals.auth.dto.ResetTokenResponse>> verifyPasswordResetOtp(
            @Valid @RequestBody OtpVerifyRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Code verified", authService.verifyPasswordResetOtp(request)));
    }

    @PostMapping("/password/reset")
    public ResponseEntity<ApiResponse<PasswordResetResponse>> resetPassword(
            @Valid @RequestBody ResetPasswordRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Password reset successfully", authService.resetPassword(request)));
    }

    @PostMapping("/refresh-token")
    public ResponseEntity<ApiResponse<AuthTokenResponse>> refreshToken(@Valid @RequestBody RefreshTokenRequest request) {
        return ResponseEntity.ok(ApiResponse.success("Token refreshed successfully", authService.refreshToken(request)));
    }

    @PostMapping("/logout")
    public ResponseEntity<ApiResponse<Void>> logout(@Valid @RequestBody LogoutRequest request) {
        authService.logout(request);
        return ResponseEntity.ok(ApiResponse.success("Logout successful", null));
    }
}
