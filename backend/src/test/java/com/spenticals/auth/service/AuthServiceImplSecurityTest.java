package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.when;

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
import com.spenticals.auth.security.JwtService;
import com.spenticals.common.enums.UserStatus;
import com.spenticals.common.exception.BadRequestException;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.Mockito;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.password.PasswordEncoder;

@ExtendWith(MockitoExtension.class)
class AuthServiceImplSecurityTest {

    private static final String EMAIL = "user@example.com";
    private static final String PHONE = "+911234567890";
    private static final java.util.UUID USER_ID = java.util.UUID.fromString("11111111-2222-3333-4444-555555555555");

    @Mock
    private UserRepository userRepository;
    @Mock
    private PasswordEncoder passwordEncoder;
    @Mock
    private JwtService jwtService;
    @Mock
    private com.spenticals.groups.service.PersonalGroupService personalGroupService;

    private final VerificationCodeStore codeStore = new InMemoryVerificationCodeStore();
    private final RefreshTokenStore refreshStore = new InMemoryRefreshTokenStore();
    private SpenticalsProperties properties;
    private AuthServiceImpl service;

    @BeforeEach
    void setUp() {
        properties = new SpenticalsProperties();
        properties.getSecurity().setRequireVerifiedEmail(false); // the proof itself: ProfileModesE2ETest
        properties.getSecurity().setOtpResendCooldownSeconds(0); // tests send repeatedly; the cooldown has its own tests
        service = new AuthServiceImpl(userRepository, passwordEncoder, jwtService, refreshStore, codeStore, properties,
                personalGroupService);
        lenient().when(jwtService.createAccessToken(any())).thenReturn("access-jwt");
        lenient().when(jwtService.accessTokenExpiresAt()).thenReturn(Instant.now().plusSeconds(900));
    }

    private User user(UserStatus status) {
        User u = new User();
        u.setId(USER_ID);
        u.setEmail(EMAIL);
        u.setPhone(PHONE);
        u.setPasswordHash("hash");
        u.setStatus(status);
        return u;
    }

    private void existingActiveUser() {
        User u = user(UserStatus.ACTIVE);
        lenient().when(userRepository.findByEmailIgnoreCase(EMAIL)).thenReturn(Optional.of(u));
        lenient().when(userRepository.findByPhone(PHONE)).thenReturn(Optional.of(u));
        lenient().when(userRepository.findById(USER_ID)).thenReturn(Optional.of(u));
    }

    private String sendOtp(String destination) {
        properties.getSecurity().setExposeDevCodes(true);
        properties.getSecurity().setOtpPhoneEnabled(true);
        return service.sendOtp(new OtpSendRequest(destination)).devOtp();
    }

    private void assertWrong(String destination, String otp) {
        assertThatThrownBy(() -> service.verifyOtp(new OtpVerifyRequest(destination, otp)))
                .isInstanceOf(BadRequestException.class)
                .hasMessage("OTP is invalid or expired");
    }

    private String wrongCode(String real) {
        return real.equals("000000") ? "111111" : "000000";
    }

    // ---- expose-dev-codes flag ----

    @Test
    void defaultsAreSecure() {
        assertThat(properties.getSecurity().isExposeDevCodes()).isFalse();
        assertThat(properties.getSecurity().getOtpMaxAttempts()).isEqualTo(5);
    }

    @Test
    void sendOtpHidesDevOtpByDefault() {
        OtpSendResponse r = service.sendOtp(new OtpSendRequest(EMAIL));
        assertThat(r.devOtp()).isNull();
        assertThat(r.destination()).isEqualTo(EMAIL);
        assertThat(r.expiresInSeconds()).isEqualTo(600);
    }

    @Test
    void sendOtpExposesSixDigitDevOtpWhenFlagOn() {
        properties.getSecurity().setExposeDevCodes(true);
        OtpSendResponse r = service.sendOtp(new OtpSendRequest(EMAIL));
        assertThat(r.devOtp()).matches("\\d{6}");
        assertThat(codeStore.peek("otp:" + EMAIL)).isPresent().get().asString().matches("[0-9a-f]{64}").isNotEqualTo(r.devOtp());
    }

    @Test
    void otpStoredAsHashEvenWhenFlagOff() {
        existingActiveUser();
        service.sendOtp(new OtpSendRequest(EMAIL));
        String stored = codeStore.peek("otp:" + EMAIL).orElseThrow();
        assertThat(stored).matches("[0-9a-f]{64}");
    }

    @Test
    void forgotPasswordHidesResetTokenByDefault() {
        existingActiveUser();
        PasswordResetResponse r = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        assertThat(r.accepted()).isTrue();
        assertThat(r.devResetToken()).isNull();
    }

    @Test
    void forgotPasswordExposesUsableResetTokenWhenFlagOn() {
        existingActiveUser();
        properties.getSecurity().setExposeDevCodes(true);
        PasswordResetResponse r = service.forgotPassword(new ForgotPasswordRequest(EMAIL));
        assertThat(r.accepted()).isTrue();
        assertThat(r.devResetToken()).isNotBlank();
        when(passwordEncoder.encode("newPass123")).thenReturn("newhash");

        PasswordResetResponse reset = service.resetPassword(new ResetPasswordRequest(r.devResetToken(), "newPass123"));

        assertThat(reset.accepted()).isTrue();
        assertThat(reset.devResetToken()).isNull();
        Mockito.verify(userRepository).save(any(User.class));
        assertThatThrownBy(() -> service.resetPassword(new ResetPasswordRequest(r.devResetToken(), "newPass123")))
                .isInstanceOf(BadRequestException.class);
    }

    // ---- forgotPassword uniformity ----

    @Test
    void forgotPasswordResponseIdenticalForExistingPhoneUnknownAndInactive_flagOff() {
        properties.getSecurity().setOtpPhoneEnabled(true);
        User active = user(UserStatus.ACTIVE);
        when(userRepository.findByEmailIgnoreCase("active@x.com")).thenReturn(Optional.of(active));
        when(userRepository.findByPhone(PHONE)).thenReturn(Optional.of(active));
        when(userRepository.findByEmailIgnoreCase("nobody@x.com")).thenReturn(Optional.empty());
        when(userRepository.findByPhone("+910000000000")).thenReturn(Optional.empty());
        when(userRepository.findByEmailIgnoreCase("inactive@x.com"))
                .thenReturn(Optional.of(user(UserStatus.INACTIVE)));

        PasswordResetResponse expected = new PasswordResetResponse(true, null);
        for (String d : new String[] {"active@x.com", PHONE, "nobody@x.com", "+910000000000", "inactive@x.com"}) {
            assertThat(service.forgotPassword(new ForgotPasswordRequest(d))).isEqualTo(expected);
        }
    }

    @Test
    void forgotPasswordUnknownInactiveAndBannedGiveNullTokenAndDoNotThrow_flagOn() {
        properties.getSecurity().setExposeDevCodes(true);
        when(userRepository.findByEmailIgnoreCase("nobody@x.com")).thenReturn(Optional.empty());
        when(userRepository.findByEmailIgnoreCase("inactive@x.com"))
                .thenReturn(Optional.of(user(UserStatus.INACTIVE)));
        when(userRepository.findByEmailIgnoreCase("banned@x.com"))
                .thenReturn(Optional.of(user(UserStatus.BANNED)));

        assertThatCode(() -> {
            for (String d : new String[] {"nobody@x.com", "inactive@x.com", "banned@x.com"}) {
                assertThat(service.forgotPassword(new ForgotPasswordRequest(d)))
                        .isEqualTo(new PasswordResetResponse(true, null));
            }
        }).doesNotThrowAnyException();
    }

    @Test
    void forgotPasswordWorksForPhoneAndNormalizesEmailCase() {
        existingActiveUser();
        properties.getSecurity().setExposeDevCodes(true);
        properties.getSecurity().setOtpPhoneEnabled(true);
        assertThat(service.forgotPassword(new ForgotPasswordRequest(PHONE)).devResetToken()).isNotBlank();
        assertThat(service.forgotPassword(new ForgotPasswordRequest("  USER@Example.com ")).devResetToken())
                .isNotBlank();
    }

    @Test
    void resetPasswordWithUnknownTokenFails() {
        assertThatThrownBy(() -> service.resetPassword(new ResetPasswordRequest("nope", "newPass123")))
                .isInstanceOf(BadRequestException.class)
                .hasMessage("Password reset token is invalid or expired");
    }

    @Test
    void resetTokenMisuseIsNotLimited() {
        existingActiveUser();
        properties.getSecurity().setExposeDevCodes(true);
        String token = service.forgotPassword(new ForgotPasswordRequest(EMAIL)).devResetToken();
        for (int i = 0; i < 20; i++) {
            String bad = "bad-" + i;
            assertThatThrownBy(() -> service.resetPassword(new ResetPasswordRequest(bad, "newPass123")))
                    .isInstanceOf(BadRequestException.class);
        }
        when(passwordEncoder.encode("newPass123")).thenReturn("h");
        assertThat(service.resetPassword(new ResetPasswordRequest(token, "newPass123")).accepted()).isTrue();
    }

    // ---- OTP attempt limit ----

    @Test
    void fourWrongThenCorrectSucceeds() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        for (int i = 0; i < 4; i++) {
            assertWrong(EMAIL, wrongCode(otp));
        }
        OtpVerifyResponse r = service.verifyOtp(new OtpVerifyRequest(EMAIL, otp));
        assertThat(r.verified()).isTrue();
        assertThat(r.verificationToken()).isNotBlank();
    }

    @Test
    void fifthWrongAttemptInvalidatesOtpSoCorrectCodeFails() {
        String otp = sendOtp(EMAIL);
        for (int i = 0; i < 5; i++) {
            assertWrong(EMAIL, wrongCode(otp));
        }
        assertThat(codeStore.peek("otp:" + EMAIL)).isEmpty();
        assertWrong(EMAIL, otp);
        assertWrong(EMAIL, wrongCode(otp));
    }

    @Test
    void sendOtpAfterLockoutIssuesFreshOtpAndResetsCounter() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        for (int i = 0; i < 5; i++) {
            assertWrong(EMAIL, wrongCode(otp));
        }
        String otp2 = sendOtp(EMAIL);
        for (int i = 0; i < 4; i++) {
            assertWrong(EMAIL, wrongCode(otp2));
        }
        assertThat(service.verifyOtp(new OtpVerifyRequest(EMAIL, otp2)).verified()).isTrue();
    }

    @Test
    void resendResetsCounterMidway() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        for (int i = 0; i < 4; i++) {
            assertWrong(EMAIL, wrongCode(otp));
        }
        String otp2 = sendOtp(EMAIL);
        assertThat(codeStore.peek("otp-attempts:" + EMAIL)).isEmpty();
        assertWrong(EMAIL, wrongCode(otp2)); // would have been the 5th without the reset
        assertThat(service.verifyOtp(new OtpVerifyRequest(EMAIL, otp2)).verified()).isTrue();
    }

    @Test
    void correctVerifyConsumesOtpAndCounter() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        assertWrong(EMAIL, wrongCode(otp));
        service.verifyOtp(new OtpVerifyRequest(EMAIL, otp));
        assertThat(codeStore.peek("otp:" + EMAIL)).isEmpty();
        assertThat(codeStore.peek("otp-attempts:" + EMAIL)).isEmpty();
        assertWrong(EMAIL, otp);
    }

    @Test
    void verifyWithoutSendingOtpFails() {
        assertWrong("nobody@example.com", "123456");
    }

    @Test
    void verifyFailsForExpiredOtp() {
        codeStore.put("otp:" + EMAIL, "123456", Duration.ofSeconds(-1));
        assertWrong(EMAIL, "123456");
    }

    @Test
    void wrongAttemptsOnUnknownDestinationDoNotCreateCounter() {
        assertWrong("ghost@example.com", "123456");
        assertThat(codeStore.peek("otp-attempts:ghost@example.com")).isEmpty();
    }

    @Test
    void countersAreIndependentPerDestination() {
        existingActiveUser();
        String emailOtp = sendOtp(EMAIL);
        String phoneOtp = sendOtp(PHONE);
        for (int i = 0; i < 5; i++) {
            assertWrong(EMAIL, wrongCode(emailOtp));
        }
        assertWrong(EMAIL, emailOtp);
        assertThat(codeStore.peek("otp:" + PHONE)).isPresent();
        assertThat(service.verifyOtp(new OtpVerifyRequest(PHONE, phoneOtp)).verified()).isTrue();
    }

    @Test
    void destinationNormalizationAppliesToAttemptCounting() {
        String otp = sendOtp("User@Example.com");
        for (int i = 0; i < 5; i++) {
            assertWrong(" USER@example.com ", wrongCode(otp));
        }
        assertWrong(EMAIL, otp);

        String phoneOtp = sendOtp("+91 12345 67890");
        for (int i = 0; i < 5; i++) {
            assertWrong(PHONE, wrongCode(phoneOtp));
        }
        assertWrong("+91 12345 67890", phoneOtp);
    }

    @Test
    void customMaxAttemptsIsHonoured() {
        properties.getSecurity().setOtpMaxAttempts(2);
        String otp = sendOtp(EMAIL);
        assertWrong(EMAIL, wrongCode(otp));
        assertWrong(EMAIL, wrongCode(otp));
        assertWrong(EMAIL, otp);
    }

    @Test
    void otpWithSurroundingWhitespaceIsAccepted() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        assertThat(service.verifyOtp(new OtpVerifyRequest(EMAIL, " " + otp + " ")).verified()).isTrue();
    }

    @Test
    void verifyOtpReturnsTokensForExistingUserAndNullForUnknown() {
        existingActiveUser();
        String otp = sendOtp(EMAIL);
        OtpVerifyResponse existing = service.verifyOtp(new OtpVerifyRequest(EMAIL, otp));
        assertThat(existing.tokens()).isNotNull();
        assertThat(existing.tokens().accessToken()).isEqualTo("access-jwt");
        assertThat(existing.tokens().tokenType()).isEqualTo("Bearer");

        when(userRepository.findByEmailIgnoreCase("new@example.com")).thenReturn(Optional.empty());
        String otp2 = sendOtp("new@example.com");
        OtpVerifyResponse unknown = service.verifyOtp(new OtpVerifyRequest("new@example.com", otp2));
        assertThat(unknown.verified()).isTrue();
        assertThat(unknown.tokens()).isNull();
    }

    // ---- regression of existing flows ----

    @Test
    void registerRefreshLogoutFlow() {
        when(userRepository.existsByEmailIgnoreCase(EMAIL)).thenReturn(false);
        when(passwordEncoder.encode("pw12345678")).thenReturn("hash");
        when(userRepository.saveAndFlush(any(User.class))).thenAnswer(i -> {
            User saved = i.getArgument(0);
            saved.setId(USER_ID);
            return saved;
        });

        var tokens = service.register(new RegisterRequest(EMAIL, null, "pw12345678", " Full Name ", null, null));
        assertThat(tokens.accessToken()).isEqualTo("access-jwt");
        assertThat(tokens.refreshToken()).isNotBlank();
        // every new user gets a PERSONAL group, created for the saved user in the same transaction
        org.mockito.Mockito.verify(personalGroupService).createFor(org.mockito.ArgumentMatchers.argThat(
                u -> USER_ID.equals(u.getId()) && EMAIL.equals(u.getEmail())));

        existingActiveUser();
        var refreshed = service.refreshToken(new RefreshTokenRequest(tokens.refreshToken()));
        assertThat(refreshed.refreshToken()).isNotEqualTo(tokens.refreshToken());
        assertThatThrownBy(() -> service.refreshToken(new RefreshTokenRequest(tokens.refreshToken())))
                .isInstanceOf(UnauthorizedException.class);

        service.logout(new LogoutRequest(refreshed.refreshToken()));
        assertThatThrownBy(() -> service.refreshToken(new RefreshTokenRequest(refreshed.refreshToken())))
                .isInstanceOf(UnauthorizedException.class);
    }

    @Test
    void loginSucceedsWithValidPasswordAndFailsOtherwise() {
        existingActiveUser();
        when(passwordEncoder.matches("good", "hash")).thenReturn(true);
        when(passwordEncoder.matches("bad", "hash")).thenReturn(false);

        assertThat(service.login(new LoginRequest(EMAIL, "good")).accessToken()).isEqualTo("access-jwt");
        assertThatThrownBy(() -> service.login(new LoginRequest(EMAIL, "bad")))
                .isInstanceOf(UnauthorizedException.class);
    }

    // ---- N-4 / N-5 ----

    @Test
    void refreshForDeletedUserIs401NotFound() {
        java.util.UUID ghost = java.util.UUID.randomUUID();
        String token = refreshStore.create(ghost, Instant.now().plusSeconds(600));
        when(userRepository.findById(ghost)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.refreshToken(new RefreshTokenRequest(token)))
                .isInstanceOf(UnauthorizedException.class)
                .hasMessage("Refresh token is invalid or expired");
    }

    @Test
    void passwordResetRevokesAllExistingRefreshSessionsButNewLoginWorks() {
        existingActiveUser();
        properties.getSecurity().setExposeDevCodes(true);
        when(passwordEncoder.encode("newPass123")).thenReturn("newhash");
        when(passwordEncoder.matches("newPass123", "newhash")).thenReturn(true);
        String s1 = refreshStore.create(USER_ID, Instant.now().plusSeconds(600));
        String s2 = refreshStore.create(USER_ID, Instant.now().plusSeconds(600));
        String token = service.forgotPassword(new ForgotPasswordRequest(EMAIL)).devResetToken();

        service.resetPassword(new ResetPasswordRequest(token, "newPass123"));

        for (String old : new String[] {s1, s2}) {
            assertThatThrownBy(() -> service.refreshToken(new RefreshTokenRequest(old)))
                    .isInstanceOf(UnauthorizedException.class);
        }
        var login = service.login(new LoginRequest(EMAIL, "newPass123"));
        assertThat(service.refreshToken(new RefreshTokenRequest(login.refreshToken())).accessToken())
                .isEqualTo("access-jwt");
    }
}
