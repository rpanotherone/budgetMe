package com.spenticals.infrastructure.notification.sms;

import java.net.http.HttpClient;
import java.time.Duration;
import java.util.Map;
import org.springframework.http.MediaType;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/**
 * Talks to the self-hosted spenticals-sms-service ({@code POST /v1/sms}, Bearer key). Deliberately NOT retried: the
 * service already fails over between sender phones, and a retry after a read timeout could text the code twice.
 */
public class SelfHostedSmsGateway implements SmsGateway {

    private final RestClient client;

    public SelfHostedSmsGateway(String baseUrl, String apiKey, int connectTimeoutMs, int readTimeoutMs) {
        JdkClientHttpRequestFactory factory = new JdkClientHttpRequestFactory(
                HttpClient.newBuilder().connectTimeout(Duration.ofMillis(connectTimeoutMs)).build());
        factory.setReadTimeout(Duration.ofMillis(readTimeoutMs));
        this.client = RestClient.builder()
                .baseUrl(baseUrl.replaceAll("/+$", ""))
                .requestFactory(factory)
                .defaultHeader("Authorization", "Bearer " + apiKey)
                .build();
    }

    @Override
    public void send(String phoneNumber, String message) {
        try {
            client.post().uri("/v1/sms").contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("to", phoneNumber, "text", message)).retrieve().toBodilessEntity();
        } catch (ResourceAccessException e) {
            throw new SmsDeliveryException("SMS service unreachable", e);
        } catch (RestClientResponseException e) {
            throw new SmsDeliveryException("SMS service answered HTTP " + e.getStatusCode().value(), e);
        }
    }
}
