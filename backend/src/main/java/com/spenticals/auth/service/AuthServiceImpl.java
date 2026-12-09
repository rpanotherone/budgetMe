package com.spenticals.auth.service;

import com.spenticals.audit.service.SecurityAuditService;
import com.spenticals.auth.dto.AuthTokenResponse;
import com.spenticals.auth.dto.ForgotPasswordRequest;
import com.spenticals.infrastructure.notification.email.EmailClient;
import com.spenticals.infrastructure.notification.email.EmailDeliveryException;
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
import com.spenticals.common.exception.ConflictException;
import com.spenticals.common.exception.DuplicateKeys;
import com.spenticals.common.exception.ResourceNotFoundException;
import com.spenticals.common.exception.SessionStoreUnavailableException;
import com.spenticals.common.exception.TooManyRequestsException;
import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.common.text.NameRules;
import com.spenticals.common.text.PhoneRules;
import com.spenticals.common.validation.NoControlCharsValidator;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.groups.service.PersonalGroupService;
import com.spenticals.users.entity.User;
import com.spenticals.users.repository.UserRepository;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Locale;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.dao.QueryTimeoutException;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.redis.RedisConnectionFailureException;
import org.springframework.data.redis.RedisSystemException;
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
    private static final String OTP_COOLDOWN_PREFIX = "otp-cd:";
    private static final String RESET_OTP_PREFIX = "reset-otp:";
    private static final String RESET_ATTEMPTS_PREFIX = "reset-attempts:";
    private static final int MAX_PASSWORD_BYTES = 72;

    private final PersonalGroupService personalGroupService;
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final RefreshTokenStore refreshTokenStore;
    private final VerificationCodeStore verificationCodeStore;
    private final LoginThrottle loginThrottle;
    /** Valid BCrypt hash made with the real encoder (so with the real cost factor); only ever compared against. */
    private final String dummyPasswordHash;
    private final SpenticalsProperties properties;
    private final SecureRandom secureRandom = new SecureRandom();
    /** Optional (setter-injected so direct construction in unit tests keeps working): null = no audit. */
    private SecurityAuditService audit;

    /** Optional (setter-injected like audit): null or disabled = the OTP is not emailed (dev codes / tests). */
    private EmailClient emailClient;
    /** Optional like emailClient: null or disabled = phone codes are not texted (dev codes / tests). */
    private com.spenticals.infrastructure.notification.sms.SmsGateway smsGateway;
    /** Sends password-reset emails off the request thread so response time never depends on account existence. */
    private java.util.concurrent.Executor mailExecutor = newMailExecutor();

    private static java.util.concurrent.Executor newMailExecutor() {
        return new java.util.concurrent.ThreadPoolExecutor(1, 2, 30, java.util.concurrent.TimeUnit.SECONDS,
                new java.util.concurrent.ArrayBlockingQueue<>(100), r -> {
                    Thread t = new Thread(r, "reset-mail");
                    t.setDaemon(true);
                    return t;
                });
    }

    /** Test hook: a direct executor makes the reset email synchronous and deterministic. */
    void setMailExecutor(java.util.concurrent.Executor mailExecutor) {
        this.mailExecutor = mailExecutor;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setAudit(SecurityAuditService audit) {
        this.audit = audit;
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setSmsGateway(com.spenticals.infrastructure.notification.sms.SmsGateway smsGateway) {
        this.smsGateway = smsGateway;
    }

    private boolean smsEnabled() {
        return smsGateway != null && smsGateway.enabled();
    }

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    public void setEmailClient(EmailClient emailClient) {
        this.emailClient = emailClient;
    }

    public AuthServiceImpl(
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService,
            RefreshTokenStore refreshTokenStore,
            VerificationCodeStore verificationCodeStore,
            SpenticalsProperties properties,
            PersonalGroupService personalGroupService) {
        this.personalGroupService = personalGroupService;
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.refreshTokenStore = refreshTokenStore;
        this.verificationCodeStore = verificationCodeStore;
        this.loginThrottle = new LoginThrottle(verificationCodeStore, properties);
        String dummy = passwordEncoder.encode("spenticals-dummy-password-" + UUID.randomUUID());
        this.dummyPasswordHash = dummy == null ? "$2a$10$7EqJtq98hPqEX7fNZaFWoOhi5BbwAeG7yTLpHhW1cE0vXwzWjbQ7S" : dummy;
        this.properties = properties;
    }

    @Override
    @Transactional
    public AuthTokenResponse register(RegisterRequest request) {
        String fullName = NameRules.normalizeName(request.fullName()); // 400 before any lookup
        String email = normalizeEmail(request.email());
        // Checked before the duplicate lookups: without proof of the mailbox nothing is revealed about accounts.
        String proof = requireEmailProof(request.verificationToken(), email);
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ConflictException(DuplicateKeys.EMAIL_MESSAGE);
        }

        String phone = request.phone() == null || request.phone().isBlank() ? null : PhoneRules.normalize(request.phone());
        if (phone != null && userRepository.existsByPhone(phone)) {
            throw new ConflictException(DuplicateKeys.PHONE_MESSAGE);
        }

        User user = new User();
        user.setEmail(email);
        user.setPhone(phone);
        user.setPasswordHash(passwordEncoder.encode(request.password()));
        user.setFullName(fullName);
        user.setStatus(UserStatus.ACTIVE);
        user.setEmailVerified(proof != null);
        user.setPreferredCurrency(normalizeCurrency(request.preferredCurrency()));
        user.setLocale(normalizeLocale(request.locale()));

        User saved;
        try {
            // flush now so a concurrent duplicate (check-then-insert race) surfaces here as a 409, not a 500
            saved = userRepository.saveAndFlush(user);
        } catch (DataIntegrityViolationException race) {
            throw DuplicateKeys.toConflict(race);
        }
        // Every user owns a PERSONAL group (ADMIN + owner), created in this same transaction: both or neither.
        personalGroupService.createFor(saved);
        if (proof != null) {
            verificationCodeStore.remove(proof); // spent only once the account exists
        }
        return createTokenResponse(saved);
    }

    /** The store key of the proof that this address was verified, or null when verification is not required. */
    private String requireEmailProof(String token, String email) {
        if (!properties.getSecurity().isRequireVerifiedEmail()) {
            return null;
        }
        if (token != null && !token.isBlank()) {
            String key = OTP_VERIFICATION_PREFIX + token.trim();
            if (verificationCodeStore.peek(key).map(email::equalsIgnoreCase).orElse(false)) {
                return key;
            }
        }
        throw new BadRequestException("Please verify your email address first");
    }

    @Override
    @Transactional(readOnly = true)
    public AuthTokenResponse login(LoginRequest request, String clientIp) {
        String identifier = normalizeDestination(request.username());
        String ip = clientIp == null || clientIp.isBlank() ? "unknown" : clientIp;
        // Lock check + atomic reservation of an identifier+IP attempt BEFORE the password is looked at (BE-042).
        loginThrottle.begin(identifier, ip);
        User user;
        try {
            user = authenticate(request);
        } catch (UnauthorizedException failed) {
            // wrong password, unknown, inactive, control characters: all counted identically
            loginThrottle.recordFailure(identifier, ip);
            if (audit != null) {
                audit.failure(SecurityAuditService.LOGIN, null, ip);
            }
            throw failed;
        }
        loginThrottle.recordSuccess(identifier, ip);
        if (audit != null) {
            audit.success(SecurityAuditService.LOGIN, user.getId(), null, null, ip);
        }
        return createTokenResponse(user);
    }

    private User authenticate(LoginRequest request) {
        // BE-044: control characters (PostgreSQL cannot look up NUL) are answered like any unknown account.
        boolean badInput = NoControlCharsValidator.containsControl(request.username());
        User user = badInput ? null : findOptionalByUsername(request.username()).orElse(null);
        boolean usable = user != null && user.getStatus() == UserStatus.ACTIVE
                && user.getPasswordHash() != null && !user.getPasswordHash().isBlank();
        // BE-070 timing parity: unknown, inactive and hash-less accounts get exactly one BCrypt compare against a
        // dummy hash of the real cost factor, so the work per request matches a known user's. BCrypt cannot match a
        // password over 72 bytes, so that case skips the compare for everyone alike.
        String hash = usable ? user.getPasswordHash() : dummyPasswordHash;
        boolean tooLong = request.password().getBytes(StandardCharsets.UTF_8).length > MAX_PASSWORD_BYTES;
        boolean matches = !tooLong && passwordEncoder.matches(request.password(), hash);
        // Same generic error for every failure (no status or existence disclosure).
        if (!usable || !matches) {
            throw new UnauthorizedException("Invalid username or password");
        }
        return user;
    }

    @Override
    public OtpSendResponse sendOtp(OtpSendRequest request) {
        String destination = normalizeDestination(request.destination());
        requireSupportedDestination(destination);
        enforceResendCooldown(destination);
        String otp = String.format(Locale.ROOT, "%06d", secureRandom.nextInt(1_000_000));
        // Only a keyed hash of (destination, code) is stored; the plaintext code never reaches the store.
        // The attempts counter is bound to the stored digest (see attemptsKey), so a resend automatically starts a fresh
        // counter: no separate, non-atomic reset step, and stale in-flight attempts can only touch the old OTP's counter.
        String digest = otpDigest(destination, otp);
        verificationCodeStore.put(OTP_PREFIX + destination, digest, OTP_TTL);
        deliverOtp(destination, otp, digest);

        return new OtpSendResponse(destination, (int) OTP_TTL.toSeconds(), exposeDevCodes() ? otp : null);
    }

    /** Phone/SMS OTP is deactivated until an SMS provider is integrated: only email destinations are accepted. */
    private void requireSupportedDestination(String destination) {
        if (!destination.contains("@") && !properties.getSecurity().isOtpPhoneEnabled()) {
            throw new BadRequestException("Phone verification is not available yet. Please use your email address.");
        }
    }

    /**
     * Emails the code when an email provider is configured and the destination is an email address (phone numbers
     * need the SMS gateway, which is not wired yet). If delivery fails the pending OTP and the resend cooldown are
     * rolled back, so the user can retry at once instead of waiting for a code that never arrived. The outcome does
     * not depend on whether an account exists (send-otp never looks accounts up), so surfacing the 503 leaks nothing.
     */
    private void deliverOtp(String destination, String otp, String digest) {
        if (!destination.contains("@")) {
            if (!smsEnabled()) {
                return;
            }
            try {
                smsGateway.send(destination, OtpSmsTemplate.verification(otp, OTP_TTL));
            } catch (RuntimeException e) {
                verificationCodeStore.removeIfEquals(OTP_PREFIX + destination, digest);
                verificationCodeStore.remove(OTP_COOLDOWN_PREFIX + destination);
                org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class)
                        .error("OTP SMS delivery failed: {}", e.getClass().getSimpleName());
                throw e instanceof com.spenticals.infrastructure.notification.sms.SmsDeliveryException ? e
                        : new com.spenticals.infrastructure.notification.sms.SmsDeliveryException("OTP SMS delivery failed", e);
            }
            return;
        }
        if (emailClient == null || !emailClient.enabled()) {
            return;
        }
        try {
            OtpEmailTemplate.Message mail = OtpEmailTemplate.verification(otp, OTP_TTL);
            emailClient.send(destination, mail.subject(), mail.text(), mail.html());
        } catch (RuntimeException e) {
            verificationCodeStore.removeIfEquals(OTP_PREFIX + destination, digest);
            verificationCodeStore.remove(OTP_COOLDOWN_PREFIX + destination);
            org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class)
                    .error("OTP email delivery failed: {}", e.getClass().getSimpleName());
            throw e instanceof EmailDeliveryException ? e : new EmailDeliveryException("OTP email delivery failed", e);
        }
    }

    /**
     * Per-destination resend cooldown, checked BEFORE a code is generated. One atomic fixed-window counter (TTL =
     * cooldown, set only on creation, so hammering never extends it): the first send of a window gets 1 and proceeds,
     * any other gets 429. Never looks up accounts, so a 429 is identical for every destination (no enumeration).
     * A blocked request leaves the pending OTP untouched. forgot-password is deliberately NOT covered (a 429 there
     * would reveal which accounts exist).
     */
    private void enforceResendCooldown(String destination) {
        int cooldown = properties.getSecurity().getOtpResendCooldownSeconds();
        if (cooldown <= 0) {
            return;
        }
        String key = OTP_COOLDOWN_PREFIX + destination;
        long n = verificationCodeStore.increment(key, Duration.ofSeconds(cooldown));
        if (n > 1) {
            long retryAfter = verificationCodeStore.remainingTtl(key)
                    .map(left -> Math.max(1L, (left.toMillis() + 999) / 1000))
                    .orElse((long) cooldown);
            throw new TooManyRequestsException(
                    "Please wait " + retryAfter + " seconds before requesting another code", retryAfter);
        }
    }

    @Override
    public OtpVerifyResponse verifyOtp(OtpVerifyRequest request) {
        String destination = normalizeDestination(request.destination());
        String invalid = "OTP is invalid or expired";
        String expectedDigest = verificationCodeStore.peek(OTP_PREFIX + destination)
                .orElseThrow(() -> new BadRequestException(invalid));

        // Count the attempt BEFORE evaluating the guess. INCR is atomic, so concurrent requests get distinct counts and
        // at most otpMaxAttempts guesses are ever compared, even for requests that were already in flight when the
        // limit was reached. The counter lives OTP_TTL from the first attempt (fixed window) and belongs to ONE OTP
        // (success or a resend replace it). Over-limit requests do NOT delete the OTP: the counter alone blocks them, and
        // deleting here could burn a valid OTP while counted, correct requests are still on their way to consume.
        int max = properties.getSecurity().getOtpMaxAttempts();
        String attemptsKey = attemptsKey(destination, expectedDigest);
        long attempts = verificationCodeStore.increment(attemptsKey, OTP_TTL);
        if (attempts > max) {
            throw new BadRequestException(invalid);
        }

        String guessDigest = otpDigest(destination, request.otp().trim());
        if (!digestsEqual(expectedDigest, guessDigest)) {
            if (attempts >= max) {
                lockOut(destination, expectedDigest);
            }
            throw new BadRequestException(invalid);
        }
        // Single-use: exactly one concurrent verifier wins the atomic consume (GETDEL / atomic remove). Re-compare the
        // consumed value so a code replaced by a resend in the meantime cannot be spent with the old guess.
        String consumed = verificationCodeStore.consume(OTP_PREFIX + destination).orElse(null);
        if (consumed == null || !digestsEqual(consumed, guessDigest)) {
            throw new BadRequestException(invalid);
        }
        verificationCodeStore.remove(attemptsKey);

        String verificationToken = UUID.randomUUID().toString();
        // The destination is kept here on purpose: the token proves "this destination was verified" for a later step.
        verificationCodeStore.put(OTP_VERIFICATION_PREFIX + verificationToken, destination, Duration.ofMinutes(15));
        AuthTokenResponse tokens = findOptionalByUsername(destination)
                .filter(user -> user.getStatus() == UserStatus.ACTIVE) // BE-041: no tokens for banned/inactive accounts
                .map(this::createTokenResponse)
                .orElse(null);
        return new OtpVerifyResponse(true, verificationToken, tokens);
    }

    private static String attemptsKey(String destination, String digest) {
        // Bound to the OTP (its digest): a resend gets a fresh counter atomically with the new digest.
        return OTP_ATTEMPTS_PREFIX + destination + "|" + digest;
    }

    private void lockOut(String destination, String expiredDigest) {
        // Burn the OTP once the last allowed attempt failed, but KEEP the attempts counter (it expires on its own): requests still in
        // flight keep getting counts above the limit instead of restarting at 1, so no further guess is ever compared.
        // Delete only the OTP that was actually compared: a fresh OTP issued by a resend in the meantime survives.
        verificationCodeStore.removeIfEquals(OTP_PREFIX + destination, expiredDigest);
    }

    private String otpDigest(String destination, String code) {
        // HMAC-SHA256 keyed from the JWT secret, so a leaked Redis dump cannot be brute-forced offline without it.
        // The key is itself a hash of the secret, so an empty secret (tests) still yields a valid non-empty key.
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(
                    MessageDigest.getInstance("SHA-256").digest(
                            ("spenticals-otp-v1|" + properties.getSecurity().getJwt().getSecret())
                                    .getBytes(StandardCharsets.UTF_8)),
                    "HmacSHA256"));
            // length-prefixed destination: unambiguous even if the guess contains separator characters
            byte[] digest = mac.doFinal((destination.length() + ":" + destination + code).getBytes(StandardCharsets.UTF_8));
            return java.util.HexFormat.of().formatHex(digest);
        } catch (java.security.GeneralSecurityException e) {
            throw new IllegalStateException(e);
        }
    }

    private static boolean digestsEqual(String a, String b) {
        return MessageDigest.isEqual(a.getBytes(StandardCharsets.UTF_8), b.getBytes(StandardCharsets.UTF_8));
    }

    @Override
    public PasswordResetResponse forgotPassword(ForgotPasswordRequest request) {
        String destination = normalizeDestination(request.destination());
        boolean email = destination.contains("@");
        boolean dev = exposeDevCodes();
        // Always return the same generic response so account existence is not revealed. Every request (known, unknown
        // or inactive account) performs the same number of store writes/deletes, so response time does not depend on
        // whether the account exists, not even while the store is down (a timeout then delays both cases equally).
        // The reset EMAIL is handed to a background thread for the same reason.
        String token = UUID.randomUUID().toString();
        boolean supported = email || properties.getSecurity().isOtpPhoneEnabled();
        User eligible = !supported ? null : findOptionalByUsername(destination)
                .filter(user -> user.getStatus() == UserStatus.ACTIVE)
                .orElse(null);
        String otp = null;
        boolean tokenStored = false;
        try {
            if (eligible != null && (email || smsEnabled())) {
                // Email flow: the emailed OTP is the credential. The reset token is minted only after it is verified
                // (verifyPasswordResetOtp), so it never exists before the mailbox owner proves access.
                otp = String.format(Locale.ROOT, "%06d", secureRandom.nextInt(1_000_000));
                verificationCodeStore.put(RESET_OTP_PREFIX + destination,
                        resetDigest(destination, otp) + "|" + eligible.getId(), OTP_TTL);
                if (dev) { // dev/test only: also expose a ready token (the legacy shortcut), never in production
                    verificationCodeStore.put(RESET_PREFIX + token, eligible.getId().toString(), RESET_TOKEN_TTL);
                    tokenStored = true;
                }
            } else if (eligible != null) {
                verificationCodeStore.put(RESET_PREFIX + token, eligible.getId().toString(), RESET_TOKEN_TTL);
                tokenStored = true;
            } else {
                verificationCodeStore.remove(RESET_PREFIX + token); // decoy op on a random key
                if (dev) {
                    verificationCodeStore.remove(RESET_PREFIX + token + "-d"); // same op count as the dev path above
                }
            }
        } catch (org.springframework.data.redis.RedisConnectionFailureException
                 | org.springframework.dao.QueryTimeoutException e) {
            org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class).error(
                    "Session store unavailable while handling forgot-password: {}", e.getClass().getSimpleName());
            otp = null;
        }
        if (otp != null) {
            sendResetOtpAsync(destination, otp);
        }
        return new PasswordResetResponse(true, dev && tokenStored ? token : null, dev ? otp : null);
    }

    private void sendResetOtpAsync(String destination, String otp) {
        boolean toEmail = destination.contains("@");
        EmailClient client = emailClient;
        if (toEmail ? (client == null || !client.enabled()) : !smsEnabled()) {
            return;
        }
        try {
            mailExecutor.execute(() -> {
                try {
                    if (!toEmail) {
                        smsGateway.send(destination, OtpSmsTemplate.passwordReset(otp, OTP_TTL));
                        return;
                    }
                    OtpEmailTemplate.Message mail = OtpEmailTemplate.passwordReset(otp, OTP_TTL);
                    client.send(destination, mail.subject(), mail.text(), mail.html());
                } catch (RuntimeException e) {
                    // Cannot tell the caller (that would reveal the account exists); the user simply requests again.
                    org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class)
                            .error("Password-reset email failed: {}", e.getClass().getSimpleName());
                }
            });
        } catch (java.util.concurrent.RejectedExecutionException busy) {
            org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class).error("Password-reset email queue is full");
        }
    }

    @Override
    public com.spenticals.auth.dto.ResetTokenResponse verifyPasswordResetOtp(OtpVerifyRequest request) {
        String destination = normalizeDestination(request.destination());
        String invalid = "Reset code is invalid or expired";
        String guess = request.otp().trim();
        String entry = verificationCodeStore.peek(RESET_OTP_PREFIX + destination).orElse(null);
        if (entry == null || entry.indexOf('|') < 0) {
            // Unknown account, no pending code, or expired: do the same work as a wrong guess (one counter increment and
            // one HMAC) so timing does not reveal whether a reset was requested for an existing account.
            verificationCodeStore.increment(RESET_ATTEMPTS_PREFIX + destination + "|none", OTP_TTL);
            resetDigest(destination, guess);
            failResetVerify();
            throw new BadRequestException(invalid);
        }
        String expectedDigest = entry.substring(0, entry.indexOf('|'));
        String userId = entry.substring(entry.indexOf('|') + 1);

        // Same guarantees as verifyOtp: attempt counted BEFORE the guess is compared (atomic), bound to this code's
        // digest, at most otpMaxAttempts guesses ever compared, code burned after the last allowed failure.
        int max = properties.getSecurity().getOtpMaxAttempts();
        String attemptsKey = RESET_ATTEMPTS_PREFIX + destination + "|" + expectedDigest;
        long attempts = verificationCodeStore.increment(attemptsKey, OTP_TTL);
        if (attempts > max) {
            failResetVerify();
            throw new BadRequestException(invalid);
        }
        String guessDigest = resetDigest(destination, guess);
        if (!digestsEqual(expectedDigest, guessDigest)) {
            if (attempts >= max) {
                verificationCodeStore.removeIfEquals(RESET_OTP_PREFIX + destination, entry);
            }
            failResetVerify();
            throw new BadRequestException(invalid);
        }
        // Single use: exactly one concurrent verifier wins the atomic consume.
        String consumed = verificationCodeStore.consume(RESET_OTP_PREFIX + destination).orElse(null);
        if (consumed == null || !digestsEqual(consumed, entry)) {
            failResetVerify();
            throw new BadRequestException(invalid);
        }
        verificationCodeStore.remove(attemptsKey);

        UUID id;
        try {
            id = UUID.fromString(userId);
        } catch (IllegalArgumentException corrupt) {
            throw new BadRequestException(invalid);
        }
        User user = userRepository.findById(id).filter(u -> u.getStatus() == UserStatus.ACTIVE).orElse(null);
        if (user == null) {
            failResetVerify();
            throw new BadRequestException(invalid);
        }
        String resetToken = UUID.randomUUID().toString();
        verificationCodeStore.put(RESET_PREFIX + resetToken, user.getId().toString(), RESET_TOKEN_TTL);
        return new com.spenticals.auth.dto.ResetTokenResponse(resetToken);
    }

    private void failResetVerify() {
        if (audit != null) {
            audit.failure(SecurityAuditService.PASSWORD_RESET, null, null);
        }
    }

    /** Domain-separated from registration OTP digests, so one kind of code can never stand in for the other. */
    private String resetDigest(String destination, String code) {
        return otpDigest("reset|" + destination, code);
    }

    @Override
    @Transactional
    public PasswordResetResponse resetPassword(ResetPasswordRequest request) {
        String resetKey = RESET_PREFIX + request.resetToken().trim();
        // Remaining lifetime, read just before the consume, so a failed reset can put the token back with it.
        Duration remaining = verificationCodeStore.remainingTtl(resetKey).orElse(RESET_TOKEN_TTL);
        // Consume FIRST (atomic, single use): this is what keeps concurrent use of one token to exactly one success.
        String userId = verificationCodeStore.consume(resetKey).orElse(null);
        if (userId == null) {
            if (audit != null) {
                audit.failure(SecurityAuditService.PASSWORD_RESET, null, null);
            }
            throw new BadRequestException("Password reset token is invalid or expired");
        }
        UUID id;
        try {
            id = UUID.fromString(userId);
        } catch (IllegalArgumentException legacyOrCorrupt) {
            // Old-format (raw email) or corrupt value: fail closed as an invalid token, never a 500.
            throw new BadRequestException("Password reset token is invalid or expired");
        }
        try {
            User user = userRepository.findById(id)
                    .orElseThrow(() -> new ResourceNotFoundException("User was not found"));
            user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
            userRepository.save(user);
            // A password reset must end every existing session (an attacker who held a refresh token loses it).
            refreshTokenStore.revokeAllForUser(user.getId());
        } catch (RedisConnectionFailureException | QueryTimeoutException | RedisSystemException
                 | SessionStoreUnavailableException storeFailure) {
            // The store failed: the surrounding transaction rolls the password change back, so no password was written.
            // Give the user their token back (best effort, same remaining lifetime) and answer 503.
            restoreResetToken(resetKey, userId, remaining);
            if (storeFailure instanceof SessionStoreUnavailableException unavailable) {
                throw unavailable;
            }
            throw new SessionStoreUnavailableException("Session store unavailable");
        }
        if (audit != null) {
            audit.success(SecurityAuditService.PASSWORD_RESET, id, null, null, null);
        }
        return new PasswordResetResponse(true, null);
    }

    private void restoreResetToken(String resetKey, String userId, Duration remaining) {
        try {
            verificationCodeStore.put(resetKey, userId, remaining);
        } catch (RuntimeException restoreFailed) {
            org.slf4j.LoggerFactory.getLogger(AuthServiceImpl.class).error(
                    "Could not restore the reset token after a store failure: {}", restoreFailed.getClass().getSimpleName());
        }
    }

    @Override
    @Transactional(readOnly = true)
    public AuthTokenResponse refreshToken(RefreshTokenRequest request) {
        RefreshTokenSession session = refreshTokenStore.consume(request.refreshToken().trim())
                .orElseThrow(() -> new UnauthorizedException("Refresh token is invalid or expired"));
        User user = userRepository.findById(session.userId())
                // A session whose user no longer exists is simply invalid (401), so clients end the session cleanly.
                .orElseThrow(() -> new UnauthorizedException("Refresh token is invalid or expired"));
        if (user.getStatus() != UserStatus.ACTIVE) {
            // BE-040: a banned/inactive account must not keep getting tokens: same generic 401 as an invalid session,
            // and every other session of that user ends too.
            refreshTokenStore.revokeAllForUser(user.getId());
            throw new UnauthorizedException("Refresh token is invalid or expired");
        }
        return createTokenResponse(user);
    }

    @Override
    public void logout(LogoutRequest request) {
        refreshTokenStore.revoke(request.refreshToken().trim());
        if (audit != null) {
            audit.success(SecurityAuditService.LOGOUT, null, null, null, null);
        }
    }

    private AuthTokenResponse createTokenResponse(User user) {
        Instant accessTokenExpiresAt = jwtService.accessTokenExpiresAt();
        Instant refreshTokenExpiresAt = Instant.now()
                .plus(properties.getSecurity().getJwt().getRefreshTokenTtlDays(), ChronoUnit.DAYS);
        return new AuthTokenResponse(
                jwtService.createAccessToken(user),
                refreshTokenStore.create(user.getId(), refreshTokenExpiresAt),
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
        // Canonical phone first; then the exact string as stored before the shared phone rule existed (those rows only
        // had spaces removed), so numbers registered earlier can still log in.
        java.util.Optional<User> byCanonical = userRepository.findByPhone(normalized);
        if (byCanonical.isPresent()) {
            return byCanonical;
        }
        String legacy = username.trim().replace(" ", "");
        return legacy.equals(normalized) ? byCanonical : userRepository.findByPhone(legacy);
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private String normalizeDestination(String destination) {
        String normalized = destination.trim();
        if (normalized.contains("@")) {
            return normalizeEmail(normalized);
        }
        // a valid phone gets its canonical E.164 form (so spellings share OTP keys, cooldown and lockout counters)
        return PhoneRules.tryNormalize(normalized).orElseGet(() -> normalized.replace(" ", ""));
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
