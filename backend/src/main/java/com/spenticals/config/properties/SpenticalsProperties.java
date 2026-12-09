package com.spenticals.config.properties;

import java.util.ArrayList;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "spenticals")
public class SpenticalsProperties {

    private Security security = new Security();
    private Storage storage = new Storage();
    private Notification notification = new Notification();
    private Payment payment = new Payment();
    private Ai ai = new Ai();

    public Security getSecurity() {
        return security;
    }

    public void setSecurity(Security security) {
        this.security = security;
    }

    public Storage getStorage() {
        return storage;
    }

    public void setStorage(Storage storage) {
        this.storage = storage;
    }

    public Notification getNotification() {
        return notification;
    }

    public void setNotification(Notification notification) {
        this.notification = notification;
    }

    public Payment getPayment() {
        return payment;
    }

    public void setPayment(Payment payment) {
        this.payment = payment;
    }

    public Ai getAi() {
        return ai;
    }

    public void setAi(Ai ai) {
        this.ai = ai;
    }

    public static class Security {
        private Jwt jwt = new Jwt();
        private Cors cors = new Cors();
        private RateLimiter rateLimiter = new RateLimiter();
        private LoginThrottle loginThrottle = new LoginThrottle();
        private GroupJoinThrottle groupJoinThrottle = new GroupJoinThrottle();
        private boolean exposeDevCodes = false;
        private int otpMaxAttempts = 5;
        /** Minimum seconds between two OTP sends to the same destination; 0 disables. Must be 0..OTP TTL (600). */
        private int otpResendCooldownSeconds = 30;
        /** Phone (SMS) OTP is deactivated until an SMS provider is wired: only email destinations are accepted. */
        private boolean otpPhoneEnabled = false;
        /** Registration needs the proof returned by /auth/otp/verify for the same e-mail address. */
        private boolean requireVerifiedEmail = true;

        public boolean isRequireVerifiedEmail() {
            return requireVerifiedEmail;
        }

        public void setRequireVerifiedEmail(boolean requireVerifiedEmail) {
            this.requireVerifiedEmail = requireVerifiedEmail;
        }

        public GroupJoinThrottle getGroupJoinThrottle() {
            return groupJoinThrottle;
        }

        public void setGroupJoinThrottle(GroupJoinThrottle groupJoinThrottle) {
            this.groupJoinThrottle = groupJoinThrottle;
        }

        public boolean isOtpPhoneEnabled() {
            return otpPhoneEnabled;
        }

        public void setOtpPhoneEnabled(boolean otpPhoneEnabled) {
            this.otpPhoneEnabled = otpPhoneEnabled;
        }

        public boolean isExposeDevCodes() {
            return exposeDevCodes;
        }

        public void setExposeDevCodes(boolean exposeDevCodes) {
            this.exposeDevCodes = exposeDevCodes;
        }

        public int getOtpResendCooldownSeconds() {
            return otpResendCooldownSeconds;
        }

        public void setOtpResendCooldownSeconds(int otpResendCooldownSeconds) {
            this.otpResendCooldownSeconds = otpResendCooldownSeconds;
        }

        public int getOtpMaxAttempts() {
            return otpMaxAttempts;
        }

        public void setOtpMaxAttempts(int otpMaxAttempts) {
            this.otpMaxAttempts = otpMaxAttempts;
        }

        public Jwt getJwt() {
            return jwt;
        }

        public void setJwt(Jwt jwt) {
            this.jwt = jwt;
        }

        public Cors getCors() {
            return cors;
        }

        public void setCors(Cors cors) {
            this.cors = cors;
        }

        public LoginThrottle getLoginThrottle() {
            return loginThrottle;
        }

        public void setLoginThrottle(LoginThrottle loginThrottle) {
            this.loginThrottle = loginThrottle;
        }

        public RateLimiter getRateLimiter() {
            return rateLimiter;
        }

        public void setRateLimiter(RateLimiter rateLimiter) {
            this.rateLimiter = rateLimiter;
        }
    }

    /**
     * Rate limit of {@code POST /groups/join} (guessing invite codes): fixed window, counts every attempt, per
     * authenticated user and per client IP, on the same store as the login lockout (Redis or memory).
     */
    public static class GroupJoinThrottle {
        private boolean enabled = true;
        private int windowMinutes = 15;
        private int maxAttemptsPerUser = 10;
        private int maxAttemptsPerIp = 30;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }

        public int getWindowMinutes() {
            return windowMinutes;
        }

        public void setWindowMinutes(int windowMinutes) {
            this.windowMinutes = windowMinutes;
        }

        public int getMaxAttemptsPerUser() {
            return maxAttemptsPerUser;
        }

        public void setMaxAttemptsPerUser(int maxAttemptsPerUser) {
            this.maxAttemptsPerUser = maxAttemptsPerUser;
        }

        public int getMaxAttemptsPerIp() {
            return maxAttemptsPerIp;
        }

        public void setMaxAttemptsPerIp(int maxAttemptsPerIp) {
            this.maxAttemptsPerIp = maxAttemptsPerIp;
        }
    }

    public static class Jwt {
        private String issuer = "spenticals";
        private String secret = "";
        private int accessTokenTtlMinutes = 15;
        private int refreshTokenTtlDays = 30;

        public String getIssuer() {
            return issuer;
        }

        public void setIssuer(String issuer) {
            this.issuer = issuer;
        }

        public String getSecret() {
            return secret;
        }

        public void setSecret(String secret) {
            this.secret = secret;
        }

        public int getAccessTokenTtlMinutes() {
            return accessTokenTtlMinutes;
        }

        public void setAccessTokenTtlMinutes(int accessTokenTtlMinutes) {
            this.accessTokenTtlMinutes = accessTokenTtlMinutes;
        }

        public int getRefreshTokenTtlDays() {
            return refreshTokenTtlDays;
        }

        public void setRefreshTokenTtlDays(int refreshTokenTtlDays) {
            this.refreshTokenTtlDays = refreshTokenTtlDays;
        }
    }

    public static class Cors {
        private List<String> allowedOrigins = new ArrayList<>();

        public List<String> getAllowedOrigins() {
            return allowedOrigins;
        }

        public void setAllowedOrigins(List<String> allowedOrigins) {
            this.allowedOrigins = allowedOrigins;
        }
    }

    /** Minimal failed-login lockout (fixed windows). The general Bucket4j limiter is module 17. */
    public static class LoginThrottle {
        private boolean enabled = true;
        private int windowMinutes = 15;
        private int maxFailuresPerIdentifierIp = 10;
        private int maxFailuresPerIdentifier = 50;
        private int maxFailuresPerIp = 100;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }

        public int getWindowMinutes() {
            return windowMinutes;
        }

        public void setWindowMinutes(int windowMinutes) {
            this.windowMinutes = windowMinutes;
        }

        public int getMaxFailuresPerIdentifierIp() {
            return maxFailuresPerIdentifierIp;
        }

        public void setMaxFailuresPerIdentifierIp(int v) {
            this.maxFailuresPerIdentifierIp = v;
        }

        public int getMaxFailuresPerIdentifier() {
            return maxFailuresPerIdentifier;
        }

        public void setMaxFailuresPerIdentifier(int v) {
            this.maxFailuresPerIdentifier = v;
        }

        public int getMaxFailuresPerIp() {
            return maxFailuresPerIp;
        }

        public void setMaxFailuresPerIp(int v) {
            this.maxFailuresPerIp = v;
        }
    }

    /**
     * General request limiter ({@code RateLimitFilter}): fixed window on the same atomic store as the login lockout
     * (Redis, or memory when {@code spenticals.stores.type=memory}). Auth endpoints are limited per client IP; write
     * requests (POST/PUT/PATCH/DELETE outside /auth) per authenticated user and per client IP.
     */
    public static class RateLimiter {
        private boolean enabled = true;
        private int windowSeconds = 60;
        /** POST /auth/** requests per IP per window. */
        private int authRequestsPerWindowPerIp = 30;
        /** Write requests per authenticated user per window. */
        private int requestsPerMinute = 120;
        /** Write requests per IP per window (all users behind one address, e.g. NAT). */
        private int writeRequestsPerWindowPerIp = 600;

        public boolean isEnabled() {
            return enabled;
        }

        public void setEnabled(boolean enabled) {
            this.enabled = enabled;
        }

        public int getWindowSeconds() {
            return windowSeconds;
        }

        public void setWindowSeconds(int windowSeconds) {
            this.windowSeconds = windowSeconds;
        }

        public int getAuthRequestsPerWindowPerIp() {
            return authRequestsPerWindowPerIp;
        }

        public void setAuthRequestsPerWindowPerIp(int v) {
            this.authRequestsPerWindowPerIp = v;
        }

        public int getRequestsPerMinute() {
            return requestsPerMinute;
        }

        public void setRequestsPerMinute(int requestsPerMinute) {
            this.requestsPerMinute = requestsPerMinute;
        }

        public int getWriteRequestsPerWindowPerIp() {
            return writeRequestsPerWindowPerIp;
        }

        public void setWriteRequestsPerWindowPerIp(int v) {
            this.writeRequestsPerWindowPerIp = v;
        }
    }

    public static class Storage {
        private String provider = "disabled";
        private String endpoint;
        private String region = "ap-south-1";
        private String bucket = "spenticals-local";
        private String accessKey;
        private String secretKey;

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getEndpoint() {
            return endpoint;
        }

        public void setEndpoint(String endpoint) {
            this.endpoint = endpoint;
        }

        public String getRegion() {
            return region;
        }

        public void setRegion(String region) {
            this.region = region;
        }

        public String getBucket() {
            return bucket;
        }

        public void setBucket(String bucket) {
            this.bucket = bucket;
        }

        public String getAccessKey() {
            return accessKey;
        }

        public void setAccessKey(String accessKey) {
            this.accessKey = accessKey;
        }

        public String getSecretKey() {
            return secretKey;
        }

        public void setSecretKey(String secretKey) {
            this.secretKey = secretKey;
        }
    }

    public static class Notification {
        private Email email = new Email();
        private Sms sms = new Sms();
        private Whatsapp whatsapp = new Whatsapp();
        private Push push = new Push();

        public Email getEmail() {
            return email;
        }

        public void setEmail(Email email) {
            this.email = email;
        }

        public Sms getSms() {
            return sms;
        }

        public void setSms(Sms sms) {
            this.sms = sms;
        }

        public Whatsapp getWhatsapp() {
            return whatsapp;
        }

        public void setWhatsapp(Whatsapp whatsapp) {
            this.whatsapp = whatsapp;
        }

        public Push getPush() {
            return push;
        }

        public void setPush(Push push) {
            this.push = push;
        }
    }

    public static class Email {
        private String provider = "disabled";
        private String fromAddress = "support@spenticals.com";
        private String host;
        private int port = 587;
        private String username;
        private String password;
        /** provider=selfhosted: base URL of the self-hosted mail service (e.g. http://localhost:8090). */
        private String baseUrl;
        /** provider=selfhosted: Bearer API key of the mail service. */
        private String apiKey;
        private int connectTimeoutMs = 2000;
        private int readTimeoutMs = 5000;
        /** Extra attempts after the first on I/O errors and 5xx (the idempotency key makes retries safe). */
        private int retries = 2;

        public String getBaseUrl() {
            return baseUrl;
        }

        public void setBaseUrl(String baseUrl) {
            this.baseUrl = baseUrl;
        }

        public String getApiKey() {
            return apiKey;
        }

        public void setApiKey(String apiKey) {
            this.apiKey = apiKey;
        }

        public int getConnectTimeoutMs() {
            return connectTimeoutMs;
        }

        public void setConnectTimeoutMs(int connectTimeoutMs) {
            this.connectTimeoutMs = connectTimeoutMs;
        }

        public int getReadTimeoutMs() {
            return readTimeoutMs;
        }

        public void setReadTimeoutMs(int readTimeoutMs) {
            this.readTimeoutMs = readTimeoutMs;
        }

        public int getRetries() {
            return retries;
        }

        public void setRetries(int retries) {
            this.retries = retries;
        }

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getFromAddress() {
            return fromAddress;
        }

        public void setFromAddress(String fromAddress) {
            this.fromAddress = fromAddress;
        }

        public String getHost() {
            return host;
        }

        public void setHost(String host) {
            this.host = host;
        }

        public int getPort() {
            return port;
        }

        public void setPort(int port) {
            this.port = port;
        }

        public String getUsername() {
            return username;
        }

        public void setUsername(String username) {
            this.username = username;
        }

        public String getPassword() {
            return password;
        }

        public void setPassword(String password) {
            this.password = password;
        }
    }

    public static class Sms {
        private String provider = "disabled";
        private String apiKey;
        private String senderId;
        private String baseUrl;
        private int connectTimeoutMs = 2000;
        private int readTimeoutMs = 10000;

        public String getBaseUrl() { return baseUrl; }
        public void setBaseUrl(String baseUrl) { this.baseUrl = baseUrl; }
        public int getConnectTimeoutMs() { return connectTimeoutMs; }
        public void setConnectTimeoutMs(int v) { this.connectTimeoutMs = v; }
        public int getReadTimeoutMs() { return readTimeoutMs; }
        public void setReadTimeoutMs(int v) { this.readTimeoutMs = v; }

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getApiKey() {
            return apiKey;
        }

        public void setApiKey(String apiKey) {
            this.apiKey = apiKey;
        }

        public String getSenderId() {
            return senderId;
        }

        public void setSenderId(String senderId) {
            this.senderId = senderId;
        }
    }

    public static class Whatsapp {
        private String provider = "disabled";
        private String apiUrl;
        private String accessToken;

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getApiUrl() {
            return apiUrl;
        }

        public void setApiUrl(String apiUrl) {
            this.apiUrl = apiUrl;
        }

        public String getAccessToken() {
            return accessToken;
        }

        public void setAccessToken(String accessToken) {
            this.accessToken = accessToken;
        }
    }

    public static class Push {
        private String provider = "disabled";
        private String firebaseCredentialsPath;

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getFirebaseCredentialsPath() {
            return firebaseCredentialsPath;
        }

        public void setFirebaseCredentialsPath(String firebaseCredentialsPath) {
            this.firebaseCredentialsPath = firebaseCredentialsPath;
        }
    }

    public static class Payment {
        private String provider = "disabled";
        private String apiKey;
        private String apiSecret;
        private String webhookSecret;

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getApiKey() {
            return apiKey;
        }

        public void setApiKey(String apiKey) {
            this.apiKey = apiKey;
        }

        public String getApiSecret() {
            return apiSecret;
        }

        public void setApiSecret(String apiSecret) {
            this.apiSecret = apiSecret;
        }

        public String getWebhookSecret() {
            return webhookSecret;
        }

        public void setWebhookSecret(String webhookSecret) {
            this.webhookSecret = webhookSecret;
        }
    }

    public static class Ai {
        private String provider = "disabled";
        private String apiKey;
        private String model = "gpt-4.1-mini";

        public String getProvider() {
            return provider;
        }

        public void setProvider(String provider) {
            this.provider = provider;
        }

        public String getApiKey() {
            return apiKey;
        }

        public void setApiKey(String apiKey) {
            this.apiKey = apiKey;
        }

        public String getModel() {
            return model;
        }

        public void setModel(String model) {
            this.model = model;
        }
    }
}
