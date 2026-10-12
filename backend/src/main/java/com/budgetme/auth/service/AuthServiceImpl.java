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
import com.budgetme.auth.security.JwtService;
import com.budgetme.common.enums.UserStatus;
import com.budgetme.common.exception.BadRequestException;
import com.budgetme.common.exception.ConflictException;
import com.budgetme.common.exception.ResourceNotFoundException;
import com.budgetme.common.exception.UnauthorizedException;
import com.budgetme.config.properties.BudgetMeProperties;
import com.budgetme.users.entity.User;
import com.budgetme.users.repository.UserRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.UUID;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AuthServiceImpl implements AuthService {

    private static final Duration OTP_TTL = Duration.ofMinutes(10);
    private static final Duration RESET_TOKEN_TTL = Duration.ofHours(1);
    private static final String OTP_PREFIX = "otp:";
    private static final String OTP_ATTEMPTS_PREFIX = "otp-attempts:";
    private static final String RESET_PREFIX = "reset:";
    private static final String OTP_VERIFICATION_PREFIX = "otp-verified:";

    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final RefreshTokenStore refreshTokenStore;
    private final VerificationCodeStore verificationCodeStore;
    private final BudgetMeProperties properties;
    private final SecureRandom secureRandom = new SecureRandom();

    public AuthServiceImpl(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            RefreshTokenStore refreshTokenStore,
            VerificationCodeStore verificationCodeStore,
            BudgetMeProperties properties) {
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.refreshTokenStore = refreshTokenStore;
        this.verificationCodeStore = verificationCodeStore;
        this.properties = properties;
    }

    @Override
    @Transactional
    public AuthTokenResponse register(RegisterRequest request) {
        String email = normalizeEmail(request.email());
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ConflictException("A user with this email already exists");
        }

        User user = new User();
        user.setEmail(email);
        user.setPhone(normalizeNullable(request.phone()));
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setFullName(request.fullName().trim());
        user.setStatus(UserStatus.ACTIVE);
        user.setPreferredCurrency(normalizeCurrency(request.preferredCurrency()));
        user.setLocale(normalizeLocale(request.locale()));

        return createTokenResponse(userRepository.save(user));
    }

    @Override
    @Transactional(readOnly = true)
    public AuthTokenResponse login(LoginRequest request) {
        User user = findByUsername(request.username());
        // Same generic error for inactive accounts and wrong passwords (no status disclosure).
        if (user.getStatus() != UserStatus.ACTIVE
                || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw new UnauthorizedException("Invalid username or password");
        }

        return createTokenResponse(user);
    }

    @Override
    public OtpSendResponse sendOtp(OtpSendRequest request) {
        String destination = normalizeDestination(request.destination());
        String otp = String.format(Locale.ROOT, "%06d", secureRandom.nextInt(1_000_000));
        verificationCodeStore.put(OTP_PREFIX + destination, otp, OTP_TTL);
        verificationCodeStore.remove(OTP_ATTEMPTS_PREFIX + destination);

        return new OtpSendResponse(destination, (int) OTP_TTL.toSeconds(), exposeDevCodes() ? otp : null);
    }

    @Override
    public OtpVerifyResponse verifyOtp(OtpVerifyRequest request) {
        String destination = normalizeDestination(request.destination());
        String expectedOtp = verificationCodeStore.peek(OTP_PREFIX + destination)
                .orElseThrow(() -> new BadRequestException("OTP is invalid or expired"));

        if (!MessageDigest.isEqual(
                expectedOtp.getBytes(StandardCharsets.UTF_8),
                request.otp().trim().getBytes(StandardCharsets.UTF_8))) {
            // Atomic INCR: concurrent wrong guesses each get a distinct count, so the limit cannot be exceeded.
            // Counter TTL = OTP_TTL from the first failure (fixed window); it may outlive the OTP by the time elapsed
            // before that first failure, but sendOtp/success/lockout always clear it, so a stale one is harmless.
            long attempts = verificationCodeStore.increment(OTP_ATTEMPTS_PREFIX + destination, OTP_TTL);
            if (attempts >= properties.getSecurity().getOtpMaxAttempts()) {
                verificationCodeStore.remove(OTP_PREFIX + destination);
                verificationCodeStore.remove(OTP_ATTEMPTS_PREFIX + destination);
            }
            throw new BadRequestException("OTP is invalid or expired");
        }
        verificationCodeStore.remove(OTP_PREFIX + destination);
        verificationCodeStore.remove(OTP_ATTEMPTS_PREFIX + destination);

        String verificationToken = UUID.randomUUID().toString();
        verificationCodeStore.put(OTP_VERIFICATION_PREFIX + verificationToken, destination, Duration.ofMinutes(15));
        AuthTokenResponse tokens = findOptionalByUsername(destination)
                .map(this::createTokenResponse)
                .orElse(null);
        return new OtpVerifyResponse(true, verificationToken, tokens);
    }

    @Override
    public PasswordResetResponse forgotPassword(ForgotPasswordRequest request) {
        String destination = normalizeDestination(request.destination());
        // Always return the same generic response so account existence is not revealed.
        String resetToken = findOptionalByUsername(destination)
                .filter(user -> user.getStatus() == UserStatus.ACTIVE)
                .map(user -> {
                    String token = UUID.randomUUID().toString();
                    try {
                        verificationCodeStore.put(RESET_PREFIX + token, user.getEmail(), RESET_TOKEN_TTL);
                    } catch (org.springframework.data.redis.RedisConnectionFailureException
                             | org.springframework.dao.QueryTimeoutException e) {
                        // Best effort: same response as unknown account (no enumeration oracle during an outage).
                        org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class).error(
                                "Session store unavailable while issuing reset token: {}", e.getClass().getSimpleName());
                        return null;
                    }
                    return token;
                })
                .orElse(null);
        return new PasswordResetResponse(true, exposeDevCodes() ? resetToken : null);
    }

    @Override
    @Transactional
    public PasswordResetResponse resetPassword(ResetPasswordRequest request) {
        String email = verificationCodeStore.consume(RESET_PREFIX + request.resetToken().trim())
                .orElseThrow(() -> new BadRequestException("Password reset token is invalid or expired"));
        User user = userRepository.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new ResourceNotFoundException("User was not found"));
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);
        return new PasswordResetResponse(true, null);
    }

    @Override
    @Transactional(readOnly = true)
    public AuthTokenResponse refreshToken(RefreshTokenRequest request) {
        RefreshTokenSession session = refreshTokenStore.consume(request.refreshToken().trim())
                .orElseThrow(() -> new UnauthorizedException("Refresh token is invalid or expired"));
        User user = userRepository.findByEmailIgnoreCase(session.email())
                .orElseThrow(() -> new ResourceNotFoundException("User was not found"));
        return createTokenResponse(user);
    }

    @Override
    public void logout(LogoutRequest request) {
        refreshTokenStore.revoke(request.refreshToken().trim());
    }

    private AuthTokenResponse createTokenResponse(User user) {
        Instant accessTokenExpiresAt = jwtService.accessTokenExpiresAt();
        Instant refreshTokenExpiresAt = Instant.now()
                .plus(properties.getSecurity().getJwt().getRefreshTokenTtlDays(), ChronoUnit.DAYS);
        return new AuthTokenResponse(
                jwtService.createAccessToken(user),
                refreshTokenStore.create(user.getId(), user.getEmail(), refreshTokenExpiresAt),
                "Bearer",
                accessTokenExpiresAt);
    }

    private boolean exposeDevCodes() {
        return properties.getSecurity().isExposeDevCodes();
    }

    private User findByUsername(String username) {
        return findOptionalByUsername(username)
                .orElseThrow(() -> new UnauthorizedException("Invalid username or password"));
    }

    private java.util.Optional<User> findOptionalByUsername(String username) {
        String normalized = normalizeDestination(username);
        if (normalized.contains("@")) {
            return userRepository.findByEmailIgnoreCase(normalized);
        }
        return userRepository.findByPhone(normalized);
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private String normalizeDestination(String destination) {
        String normalized = destination.trim();
        return normalized.contains("@") ? normalizeEmail(normalized) : normalized.replace(" ", "");
    }

    private String normalizeCurrency(String currency) {
        return currency == null || currency.isBlank() ? "INR" : currency.trim().toUpperCase(Locale.ROOT);
    }

    private String normalizeLocale(String locale) {
        return locale == null || locale.isBlank() ? "en-IN" : locale.trim();
    }

    private String normalizeNullable(String value) {
        return value == null || value.isBlank() ? null : value.trim().replace(" ", "");
    }
}
