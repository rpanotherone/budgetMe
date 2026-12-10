package com.spenticals.infrastructure.notification.push;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.GeneralSecurityException;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.Signature;
import java.security.spec.PKCS8EncodedKeySpec;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;

/**
 * Firebase Cloud Messaging (HTTP v1), which also delivers to iPhones once an APNs key is added in Firebase. Signs in
 * with the service account file: a signed JWT is exchanged for a short-lived access token, cached until near expiry.
 */
public class FcmPushNotificationGateway implements PushNotificationGateway {

    private static final String SCOPE = "https://www.googleapis.com/auth/firebase.messaging";
    private static final ObjectMapper JSON = new ObjectMapper();

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final String sendUrl;
    private final String tokenUrl;
    private final String clientEmail;
    private final PrivateKey key;
    private String accessToken;
    private Instant expiresAt = Instant.EPOCH;

    public FcmPushNotificationGateway(Path serviceAccount) {
        this(serviceAccount, "https://fcm.googleapis.com");
    }

    FcmPushNotificationGateway(Path serviceAccount, String apiBase) {
        try {
            JsonNode account = JSON.readTree(Files.readString(serviceAccount));
            this.clientEmail = required(account, "client_email");
            this.tokenUrl = required(account, "token_uri");
            this.sendUrl = apiBase + "/v1/projects/" + required(account, "project_id") + "/messages:send";
            String pem = required(account, "private_key").replaceAll("-----[A-Z ]+-----", "").replaceAll("\\s", "");
            this.key = KeyFactory.getInstance("RSA")
                    .generatePrivate(new PKCS8EncodedKeySpec(Base64.getDecoder().decode(pem)));
        } catch (IOException | GeneralSecurityException | IllegalArgumentException e) {
            // The message must not carry the file content: it holds a private key.
            throw new IllegalStateException("Cannot read the Firebase service account file (FIREBASE_CREDENTIALS_PATH)");
        }
    }

    @Override
    public void send(String deviceToken, String title, String body) {
        try {
            String payload = JSON.writeValueAsString(Map.of("message",
                    Map.of("token", deviceToken, "notification", Map.of("title", title, "body", body))));
            HttpResponse<String> response = http.send(HttpRequest.newBuilder(URI.create(sendUrl))
                    .timeout(Duration.ofSeconds(10))
                    .header("Authorization", "Bearer " + accessToken())
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(payload)).build(), HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() == 404 || response.body().contains("UNREGISTERED")) {
                throw new PushTokenInvalidException("Unknown device token");
            }
            if (response.statusCode() / 100 != 2) {
                throw new IllegalStateException("FCM refused the message: HTTP " + response.statusCode());
            }
        } catch (IOException e) {
            throw new IllegalStateException("FCM unavailable", e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new IllegalStateException("Interrupted while sending", e);
        }
    }

    private synchronized String accessToken() throws IOException, InterruptedException {
        Instant now = Instant.now();
        if (accessToken != null && now.isBefore(expiresAt)) {
            return accessToken;
        }
        String form = "grant_type=" + URLEncoder.encode("urn:ietf:params:oauth:grant-type:jwt-bearer",
                StandardCharsets.UTF_8) + "&assertion=" + assertion(now);
        HttpResponse<String> response = http.send(HttpRequest.newBuilder(URI.create(tokenUrl))
                .timeout(Duration.ofSeconds(10))
                .header("Content-Type", "application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(form)).build(), HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) {
            throw new IllegalStateException("Firebase sign-in failed: HTTP " + response.statusCode());
        }
        JsonNode token = JSON.readTree(response.body());
        accessToken = required(token, "access_token");
        expiresAt = now.plusSeconds(Math.max(60, token.path("expires_in").asLong(3600) - 120));
        return accessToken;
    }

    private String assertion(Instant now) throws IOException {
        Base64.Encoder url = Base64.getUrlEncoder().withoutPadding();
        String head = url.encodeToString(JSON.writeValueAsBytes(Map.of("alg", "RS256", "typ", "JWT")));
        String claims = url.encodeToString(JSON.writeValueAsBytes(Map.of("iss", clientEmail, "scope", SCOPE,
                "aud", tokenUrl, "iat", now.getEpochSecond(), "exp", now.getEpochSecond() + 3600)));
        try {
            Signature signer = Signature.getInstance("SHA256withRSA");
            signer.initSign(key);
            signer.update((head + "." + claims).getBytes(StandardCharsets.US_ASCII));
            return head + "." + claims + "." + url.encodeToString(signer.sign());
        } catch (GeneralSecurityException e) {
            throw new IllegalStateException("Cannot sign the Firebase request", e);
        }
    }

    private static String required(JsonNode node, String field) {
        String value = node.path(field).asText("");
        if (value.isEmpty()) {
            throw new IllegalArgumentException("missing " + field);
        }
        return value;
    }
}
