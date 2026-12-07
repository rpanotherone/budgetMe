package com.spenticals.auth.security;

import com.spenticals.auth.service.VerificationCodeStore;
import com.spenticals.common.web.ApiResponse;
import com.spenticals.config.properties.SpenticalsProperties;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Set;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/**
 * General request limiter (module 17-lite). Fixed windows on the same atomic {@link VerificationCodeStore} counters as
 * the login lockout, so it is Redis-backed in production and in-memory when {@code spenticals.stores.type=memory}.
 * <ul>
 *   <li>{@code POST <base>/auth/**}: per client IP.</li>
 *   <li>Other writes (POST/PUT/PATCH/DELETE) of an authenticated caller: per user and per client IP.</li>
 * </ul>
 * If the store is down the limit is skipped with a warning (fail open): the endpoints behind keep their own store
 * handling, some of which must stay uniform (forgot-password).
 * Over the limit: 429 + {@code Retry-After} in the usual {@link ApiResponse} envelope. Keys carry only a hash of the
 * user principal and the IP (the Redis store hashes everything after the first colon too). Runs after the JWT filter.
 * The client IP is {@code getRemoteAddr()} only (forwarded headers count only if the server is configured for them).
 */
@Component
public class RateLimitFilter extends OncePerRequestFilter {

    private static final Logger log = LoggerFactory.getLogger(RateLimitFilter.class);
    private static final String PREFIX = "rate:";
    private static final Set<String> WRITE_METHODS = Set.of("POST", "PUT", "PATCH", "DELETE");

    private final VerificationCodeStore store;
    private final SpenticalsProperties.RateLimiter config;
    private final ObjectMapper objectMapper;
    private final String authPrefix;

    public RateLimitFilter(VerificationCodeStore store, SpenticalsProperties properties, ObjectMapper objectMapper,
            @Value("${spenticals.api.base-path:/api/v1}") String apiBasePath) {
        this.store = store;
        this.config = properties.getSecurity().getRateLimiter();
        this.objectMapper = objectMapper;
        String base = apiBasePath == null ? "" : apiBasePath.trim();
        if ("/".equals(base)) {
            base = "";
        }
        if (!base.isEmpty() && !base.startsWith("/")) {
            base = "/" + base;
        }
        this.authPrefix = (base.endsWith("/") ? base.substring(0, base.length() - 1) : base) + "/auth/";
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        if (!config.isEnabled() || !WRITE_METHODS.contains(request.getMethod())) {
            chain.doFilter(request, response);
            return;
        }
        String ip = request.getRemoteAddr() == null ? "unknown" : request.getRemoteAddr();
        Duration window = Duration.ofSeconds(Math.max(1, config.getWindowSeconds()));
        boolean auth = request.getRequestURI().startsWith(authPrefix);
        try {
            Long retry = null;
            if (auth) {
                retry = over(PREFIX + "auth-ip|" + ip, config.getAuthRequestsPerWindowPerIp(), window);
            } else {
                String user = authenticatedUser();
                if (user != null) {
                    retry = over(PREFIX + "w-user|" + hash(user), config.getRequestsPerMinute(), window);
                    Long ipRetry = over(PREFIX + "w-ip|" + ip, config.getWriteRequestsPerWindowPerIp(), window);
                    if (retry == null) {
                        retry = ipRetry;
                    }
                }
            }
            if (retry != null) {
                writeJson(response, 429, "Too many requests. Try again later.", retry);
                return;
            }
        } catch (RuntimeException storeFailure) {
            // Fail OPEN everywhere: the auth endpoints decide for themselves how to answer a store outage (some must stay
            // uniform, e.g. forgot-password), so this filter must never change that answer.
            log.warn("Rate limiter store unavailable, limit skipped: {}", storeFailure.getClass().getSimpleName());
        }
        chain.doFilter(request, response);
    }

    /** Counts one request; returns Retry-After seconds when over {@code max}, else null. */
    private Long over(String key, int max, Duration window) {
        long n = store.increment(key, window);
        if (n <= max) {
            return null;
        }
        return store.remainingTtl(key).map(d -> Math.max(1L, (d.toMillis() + 999) / 1000)).orElse(window.toSeconds());
    }

    private void writeJson(HttpServletResponse response, int status, String message, Long retryAfter)
            throws IOException {
        response.setStatus(status);
        if (retryAfter != null) {
            response.setHeader("Retry-After", String.valueOf(retryAfter));
        }
        response.setContentType("application/json");
        response.setCharacterEncoding(StandardCharsets.UTF_8.name());
        objectMapper.writeValue(response.getOutputStream(), ApiResponse.failure(message));
    }

    private static String authenticatedUser() {
        Authentication a = SecurityContextHolder.getContext().getAuthentication();
        return a != null && a.isAuthenticated() && a.getName() != null && !"anonymousUser".equals(a.getName())
                ? a.getName() : null;
    }

    private static String hash(String value) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)), 0, 16);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
