package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.auth.dto.OtpSendRequest;
import com.spenticals.auth.dto.OtpVerifyRequest;
import com.spenticals.auth.dto.PasswordResetResponse;
import com.spenticals.auth.dto.ResetPasswordRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.email.EmailDeliveryException;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

/** Forgot-password by email: emailed code -> verify -> single-use reset token -> reset. */
class PasswordResetOtpTest {

    private static final String EMAIL = "user@example.com";
    private static final UUID USER_ID = UUID.fromString("11111111-2222-3333-4444-555555555555");

    private final List<String[]> sent = new ArrayList<>();
    private boolean mailFails;
    private SpenticalsProperties props;
    private User user;
    private AuthServiceImpl service;

    @BeforeEach
    void setUp() {
        props = new SpenticalsProperties();
        props.getSecurity().setOtpResendCooldownSeconds(0);
        props.getSecurity().setOtpMaxAttempts(3);
        user = new User();
        user.setId(USER_ID);
        user.setEmail(EMAIL);
        user.setStatus(UserStatus.ACTIVE);
        user.setPasswordHash("old");
        UserRepository users = mock(UserRepository.class);
        when(users.findByEmailIgnoreCase(EMAIL)).thenReturn(Optional.of(user));
        when(users.findById(USER_ID)).thenAnswer(i -> Optional.of(user));
        JwtService jwt = mock(JwtService.class);
        when(jwt.createAccessToken(any())).thenReturn("jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(60));
        PasswordEncoder enc = mock(PasswordEncoder.class);
        when(enc.encode(any())).thenReturn("enc");
        service = new AuthServiceImpl(users, enc, jwt, new InMemoryRefreshTokenStore(), new InMemoryVerificationCodeStore(),
                props, mock(com.spenticals.groups.service.PersonalGroupService.class));
        service.setEmailClient(new EmailClient() {
            @Override
            public void send(String to, String subject, String body) {
                if (mailFails) {
                    throw new EmailDeliveryException("down");
                }
                sent.add(new String[] {to, subject, body});
            }
        });
        service.setMailExecutor(Runnable::run); // deterministic: the "background" email runs inline
    }

    private String lastCode() {
        Matcher m = Pattern.compile("\\b(\\d{6})\\b").matcher(sent.get(sent.size() - 1)[2]);
        assertThat(m.find()).isTrue();
        return m.group(1);
    }

    private String verify(String code) {
        return service.verifyPasswordResetOtp(new OtpVerifyRequest(EMAIL, code)).resetToken();
    }

    @Test
    void emailedCodeVerifiesAndTheTokenResetsThePasswordOnce() {
        PasswordResetResponse r = service.forgotPassword(new ForgotPasswordRequest("  User@Example.com "));
        assertThat(r).isEqualTo(new PasswordResetResponse(true, null)); // nothing leaks without the dev flag
        assertThat(sent).hasSize(1);
        assertThat(sent.get(0)[0]).isEqualTo(EMAIL);
        assertThat(sent.get(0)[1]).isEqualTo("Your Spenticals password reset code");

        String token = verify(lastCode());
        service.resetPassword(new ResetPasswordRequest(token, "newPass123"));
        assertThat(user.getPasswordHash()).isEqualTo("enc");

        assertThatThrownBy(() -> service.resetPassword(new ResetPasswordRequest(token, "newPass123")))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> verify(lastCode())).as("the code is single use").isInstanceOf(BadRequestException.class);
    }

    @Test
    void unknownAndInactiveAccountsGetTheSameResponseAndNoEmail() {
        PasswordResetResponse known = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        sent.clear();
        PasswordResetResponse unknown = service.forgotPassword(new ForgotPasswordRequest("ghost@example.com"));
        user.setStatus(UserStatus.INACTIVE);
        PasswordResetResponse inactive = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        assertThat(unknown).isEqualTo(known);
        assertThat(inactive).isEqualTo(known);
        assertThat(sent).isEmpty();
        assertThatThrownBy(() -> service.verifyPasswordResetOtp(new OtpVerifyRequest("ghost@example.com", "123456")))
                .isInstanceOf(BadRequestException.class).hasMessage("Reset code is invalid or expired");
    }

    @Test
    void wrongCodeIsRejectedAndTheCodeIsBurnedAfterTheLastAllowedAttempt() {
        service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        String code = lastCode();
        String wrong = code.equals("000000") ? "000001" : "000000";
        for (int i = 0; i < 3; i++) {
            assertThatThrownBy(() -> verify(wrong)).isInstanceOf(BadRequestException.class);
        }
        // attempts exhausted: even the right code no longer works
        assertThatThrownBy(() -> verify(code)).isInstanceOf(BadRequestException.class);
    }

    @Test
    void aRegistrationOtpCannotStandInForAResetCode() {
        String registrationCode = service.sendOtp(new OtpSendRequest(EMAIL)) == null ? null : lastCode();
        service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        String resetCode = lastCode();
        if (!registrationCode.equals(resetCode)) { // (equal only by 1-in-a-million chance; then the check is moot)
            assertThatThrownBy(() -> verify(registrationCode)).isInstanceOf(BadRequestException.class);
        }
        // and vice versa: the reset code does not verify as a registration OTP
        assertThatThrownBy(() -> service.verifyOtp(new OtpVerifyRequest(EMAIL, resetCode)))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void aFailingMailServiceDoesNotChangeTheResponse() {
        PasswordResetResponse ok = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        mailFails = true;
        assertThat(service.forgotPassword(new ForgotPasswordRequest(EMAIL))).isEqualTo(ok);
    }

    @Test
    void devFlagExposesTheCodeAndTokenButStillRequiresTheCodeInProduction() {
        props.getSecurity().setExposeDevCodes(true);
        PasswordResetResponse r = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        assertThat(r.devOtp()).matches("\\d{6}");
        assertThat(r.devResetToken()).isNotBlank();
        assertThat(verify(r.devOtp())).isNotBlank();
    }

    @Test
    void phoneIsDeactivated() {
        props.getSecurity().setExposeDevCodes(true);
        assertThatThrownBy(() -> service.sendOtp(new OtpSendRequest("+919876543210")))
                .isInstanceOf(BadRequestException.class).hasMessageContaining("email");
        PasswordResetResponse r = service.forgotPassword(new ForgotPasswordRequest("+919876543210"));
        assertThat(r.accepted()).isTrue();
        assertThat(r.devOtp()).isNull();
        assertThat(r.devResetToken()).isNull();
        assertThat(sent).isEmpty();
    }
}
