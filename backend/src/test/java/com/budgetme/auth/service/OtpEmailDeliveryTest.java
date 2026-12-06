package com.budgetme.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.budgetme.auth.dto.OtpSendRequest;
import com.budgetme.auth.dto.OtpVerifyRequest;
import com.budgetme.auth.security.JwtService;
import com.budgetme.common.exception.BadRequestException;
import com.budgetme.config.properties.BudgetMeProperties;
import com.budgetme.infrastructure.notification.email.EmailClient;
import com.budgetme.infrastructure.notification.email.EmailDeliveryException;
import com.budgetme.users.repository.UserRepository;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.PasswordEncoder;

/** send-otp emails the code through the configured provider; a failed delivery rolls the OTP and cooldown back. */
class OtpEmailDeliveryTest {

    private static final String EMAIL = "user@example.com";

    private static class FakeEmail implements EmailClient {
        final List<String[]> sent = new ArrayList<>();
        boolean fail;
        boolean enabled = true;

        @Override public boolean enabled() { return enabled; }

        @Override
        public void send(String to, String subject, String body) {
            if (fail) {
                throw new EmailDeliveryException("down");
            }
            sent.add(new String[] {to, subject, body});
        }
    }

    private static AuthServiceImpl service(FakeEmail email, boolean exposeDevCodes) {
        BudgetMeProperties p = new BudgetMeProperties();
        p.getSecurity().setExposeDevCodes(exposeDevCodes);
        p.getSecurity().setOtpResendCooldownSeconds(60);
        JwtService jwt = mock(JwtService.class);
        when(jwt.createAccessToken(any())).thenReturn("jwt");
        when(jwt.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(60));
        PasswordEncoder enc = mock(PasswordEncoder.class);
        when(enc.encode(any())).thenReturn("enc");
        AuthServiceImpl s = new AuthServiceImpl(mock(UserRepository.class), enc, jwt, new InMemoryRefreshTokenStore(),
                new InMemoryVerificationCodeStore(), p, mock(com.budgetme.groups.service.PersonalGroupService.class));
        s.setEmailClient(email);
        return s;
    }

    private static String codeIn(String body) {
        Matcher m = Pattern.compile("\\b(\\d{6})\\b").matcher(body);
        assertThat(m.find()).isTrue();
        return m.group(1);
    }

    @Test
    void emailsTheSameCodeThatVerifies() {
        FakeEmail email = new FakeEmail();
        AuthServiceImpl s = service(email, false);

        assertThat(s.sendOtp(new OtpSendRequest("  User@Example.com ")).devOtp()).isNull();

        assertThat(email.sent).hasSize(1);
        assertThat(email.sent.get(0)[0]).isEqualTo(EMAIL);
        assertThat(email.sent.get(0)[1]).isEqualTo("Your BudgetMe verification code");
        assertThat(email.sent.get(0)[2]).contains("10 minutes");
        assertThat(s.verifyOtp(new OtpVerifyRequest(EMAIL, codeIn(email.sent.get(0)[2]))).verified()).isTrue();
    }

    @Test
    void failedDeliveryRollsBackSoTheUserCanRetryImmediately() {
        FakeEmail email = new FakeEmail();
        email.fail = true;
        AuthServiceImpl s = service(email, false);

        assertThatThrownBy(() -> s.sendOtp(new OtpSendRequest(EMAIL))).isInstanceOf(EmailDeliveryException.class);
        // no pending OTP is left behind
        assertThatThrownBy(() -> s.verifyOtp(new OtpVerifyRequest(EMAIL, "123456"))).isInstanceOf(BadRequestException.class);

        // and no cooldown: the retry is not a 429
        email.fail = false;
        s.sendOtp(new OtpSendRequest(EMAIL));
        assertThat(email.sent).hasSize(1);
    }

    @Test
    void disabledProviderDoesNotSendOrFail() {
        FakeEmail email = new FakeEmail();
        email.enabled = false;
        assertThat(service(email, true).sendOtp(new OtpSendRequest(EMAIL)).devOtp()).hasSize(6);
        assertThat(email.sent).isEmpty();
    }

    @Test
    void phoneDestinationsAreRejectedWhileSmsIsDeactivated() {
        FakeEmail email = new FakeEmail();
        assertThatThrownBy(() -> service(email, true).sendOtp(new OtpSendRequest("+919876543210")))
                .isInstanceOf(BadRequestException.class).hasMessageContaining("email");
        assertThat(email.sent).isEmpty();
    }
}
