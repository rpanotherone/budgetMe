package com.spenticals.infrastructure.notification.email;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.HttpServerErrorException;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/**
 * Talks to the self-hosted spenticals-mail-service ({@code POST /v1/emails}, Bearer key). I/O errors and 5xx are retried;
 * one idempotency key per send() call is reused across the retries, so a retry can never deliver the code twice.
 * 4xx (bad key, validation, 429 quota) are not retried.
 */
public class SelfHostedEmailClient implements EmailClient {

    private static final Logger log = LoggerFactory.getLogger(SelfHostedEmailClient.class);

    private final RestClient client;
    private final int retries;
    private final long backoffMs;

    public SelfHostedEmailClient(String baseUrl, String apiKey, int connectTimeoutMs, int readTimeoutMs, int retries) {
        this(baseUrl, apiKey, connectTimeoutMs, readTimeoutMs, retries, 250);
    }

    SelfHostedEmailClient(String baseUrl, String apiKey, int connectTimeoutMs, int readTimeoutMs, int retries,
            long backoffMs) {
        JdkClientHttpRequestFactory factory = new JdkClientHttpRequestFactory(
                HttpClient.newBuilder().connectTimeout(Duration.ofMillis(connectTimeoutMs)).build());
        factory.setReadTimeout(Duration.ofMillis(readTimeoutMs));
        this.client = RestClient.builder()
                .baseUrl(baseUrl.replaceAll("/+$", ""))
                .requestFactory(factory)
                .defaultHeader("Authorization", "Bearer " + apiKey)
                .build();
        this.retries = Math.max(0, retries);
        this.backoffMs = backoffMs;
    }

    @Override
    public void send(String to, String subject, String body) {
        send(to, subject, body, null);
    }

    @Override
    public void send(String to, String subject, String text, String html) {
        Map<String, String> payload = new java.util.LinkedHashMap<>();
        payload.put("to", to);
        payload.put("subject", subject);
        payload.put("text", text);
        if (html != null && !html.isBlank()) {
            payload.put("html", html);
        }
        payload.put("idempotencyKey", UUID.randomUUID().toString());
        for (int attempt = 0; ; attempt++) {
            try {
                client.post().uri("/v1/emails").contentType(MediaType.APPLICATION_JSON).body(payload)
                        .retrieve().toBodilessEntity();
                return;
            } catch (ResourceAccessException | HttpServerErrorException e) {
                if (attempt >= retries) {
                    throw new EmailDeliveryException("Mail service unavailable", e);
                }
                log.warn("mail service call failed (attempt {}/{}): {}", attempt + 1, retries + 1,
                        e.getClass().getSimpleName());
                pause(backoffMs * (attempt + 1));
            } catch (RestClientResponseException e) {
                // 4xx: our request/credentials/quota is the problem; retrying will not help
                throw new EmailDeliveryException("Mail service rejected the request: HTTP " + e.getStatusCode().value(), e);
            }
        }
    }

    private static void pause(long ms) {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException ie) {
            Thread.currentThread().interrupt();
            throw new EmailDeliveryException("Interrupted while retrying", ie);
        }
    }
}
