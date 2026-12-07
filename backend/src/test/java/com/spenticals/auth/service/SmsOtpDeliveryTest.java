package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.auth.dto.OtpSendRequest;
import com.spenticals.auth.dto.OtpVerifyRequest;
import com.spenticals.auth.dto.ResetPasswordRequest;
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.infrastructure.notification.sms.SmsDeliveryException;
import com.spenticals.infrastructure.notification.sms.SmsGateway;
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

/** Phone OTP + forgot-password by SMS through the configured gateway. */
class SmsOtpDeliveryTest {

    private static final String PHONE = "+916394653716";

    private final List<String[]> texts = new ArrayList<>();
    private boolean fail;
    private boolean enabled = true;
    private User user;
    private AuthServiceImpl service;

    @BeforeEach
    void setUp() {
        SpenticalsProperties p = new SpenticalsProperties();
        p.getSecurity().setOtpPhoneEnabled(true);
        p.getSecurity().setOtpResendCooldownSeconds(60);
        user = new User();
        user.setId(UUID.randomUUID());
        user.setPhone(PHONE);
        user.setStatus(UserStatus.ACTIVE);
        user.setPasswordHash("old");
        UserRepository users = mock(UserRepository.class);
        when(users.findByPhone(PHONE)).thenReturn(Optional.of(user));
        when(users.findById(user.getId())).thenAnswer(i -> Optional.of(user));
        JwtService jwt = mock(JwtService.class);
        when(jwt.createAccessToken(any())).thenReturn("jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(60));
        PasswordEncoder enc = mock(PasswordEncoder.class);
        when(enc.encode(any())).thenReturn("enc");
        service = new AuthServiceImpl(users, enc, jwt, new InMemoryRefreshTokenStore(), new InMemoryVerificationCodeStore(),
                p, mock(com.spenticals.groups.service.PersonalGroupService.class));
        service.setSmsGateway(new SmsGateway() {
            @Override public boolean enabled() { return enabled; }
            @Override public void send(String to, String message) {
                if (fail) throw new SmsDeliveryException("down");
                texts.add(new String[] {to, message});
            }
        });
        service.setMailExecutor(Runnable::run);
    }

    private String lastCode() {
        Matcher m = Pattern.compile("\\b(\\d{6})\\b").matcher(texts.get(texts.size() - 1)[1]);
        assertThat(m.find()).isTrue();
        return m.group(1);
    }

    @Test
    void textsTheSameCodeThatVerifies() {
        assertThat(service.sendOtp(new OtpSendRequest("+91 63946 53716")).devOtp()).isNull();
        assertThat(texts).hasSize(1);
        assertThat(texts.get(0)[0]).isEqualTo(PHONE);
        assertThat(texts.get(0)[1]).startsWith("Spenticals:").contains("10 min").hasSizeLessThan(160);
        assertThat(service.verifyOtp(new OtpVerifyRequest(PHONE, lastCode())).verified()).isTrue();
    }

    @Test
    void failedSmsRollsBackSoTheUserCanRetryAtOnce() {
        fail = true;
        assertThatThrownBy(() -> service.sendOtp(new OtpSendRequest(PHONE))).isInstanceOf(SmsDeliveryException.class);
        assertThatThrownBy(() -> service.verifyOtp(new OtpVerifyRequest(PHONE, "123456"))).isInstanceOf(BadRequestException.class);
        fail = false;
        service.sendOtp(new OtpSendRequest(PHONE)); // not a 429: the cooldown was rolled back
        assertThat(texts).hasSize(1);
    }

    @Test
    void disabledGatewayDoesNotTextOrFail() {
        enabled = false;
        service.sendOtp(new OtpSendRequest(PHONE));
        assertThat(texts).isEmpty();
    }

    @Test
    void forgotPasswordByPhoneNeedsTheTextedCodeThenResets() {
        var r = service.forgotPassword(new ForgotPasswordRequest(PHONE));
        assertThat(r.devResetToken()).isNull();
        assertThat(texts).hasSize(1);
        assertThat(texts.get(0)[1]).contains("password reset code");
        String token = service.verifyPasswordResetOtp(new OtpVerifyRequest(PHONE, lastCode())).resetToken();
        service.resetPassword(new ResetPasswordRequest(token, "newPass123"));
        assertThat(user.getPasswordHash()).isEqualTo("enc");
    }

    @Test
    void unknownNumberGetsTheSameResponseAndNoText() {
        var known = service.forgotPassword(new ForgotPasswordRequest(PHONE));
        texts.clear();
        var unknown = service.forgotPassword(new ForgotPasswordRequest("+919999999999"));
        assertThat(unknown).isEqualTo(known);
        assertThat(texts).isEmpty();
    }
}
