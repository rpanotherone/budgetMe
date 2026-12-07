package com.spenticals.auth.security;

import com.spenticals.common.exception.UnauthorizedException;
import com.spenticals.config.properties.SpenticalsProperties;
import com.spenticals.users.entity.User;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.stereotype.Service;

@Service
public class JwtService {

    private static final Base64.Encoder URL_ENCODER = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder URL_DECODER = Base64.getUrlDecoder();
    private static final TypeReference<Map<String, Object>> MAP_TYPE = new TypeReference<>() {
    };

    private final SpenticalsProperties properties;
    private final ObjectMapper objectMapper;

    public JwtService(SpenticalsProperties properties, ObjectMapper objectMapper) {
        this.properties = properties;
        this.objectMapper = objectMapper;
    }

    public String createAccessToken(User user) {
        Instant expiresAt = accessTokenExpiresAt();
        Map<String, Object> header = Map.of("alg", "HS256", "typ", "JWT");
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("iss", properties.getSecurity().getJwt().getIssuer());
        payload.put("sub", user.getEmail());
        payload.put("uid", user.getId().toString());
        payload.put("iat", Instant.now().getEpochSecond());
        payload.put("exp", expiresAt.getEpochSecond());

        return sign(header, payload);
    }

    public JwtClaims validate(String token) {
        try {
            String[] parts = token.split("\\.");
            if (parts.length != 3) {
                throw new UnauthorizedException("Invalid access token");
            }

            String unsigned = parts[0] + "." + parts[1];
            String expectedSignature = hmacSha256(unsigned);
            if (!java.security.MessageDigest.isEqual(
                    expectedSignature.getBytes(StandardCharsets.UTF_8), parts[2].getBytes(StandardCharsets.UTF_8))) {
                throw new UnauthorizedException("Invalid access token signature");
            }

            Map<String, Object> payload = readJson(parts[1]);
            if (!properties.getSecurity().getJwt().getIssuer().equals(payload.get("iss"))) {
                throw new UnauthorizedException("Invalid access token issuer");
            }

            Instant expiresAt = Instant.ofEpochSecond(((Number) payload.get("exp")).longValue());
            if (expiresAt.isBefore(Instant.now())) {
                throw new UnauthorizedException("Access token expired");
            }

            return new JwtClaims(
                    UUID.fromString((String) payload.get("uid")),
                    (String) payload.get("sub"),
                    expiresAt);
        } catch (UnauthorizedException ex) {
            throw ex;
        } catch (Exception ex) {
            throw new UnauthorizedException("Invalid access token");
        }
    }

    public Instant accessTokenExpiresAt() {
        return Instant.now().plus(properties.getSecurity().getJwt().getAccessTokenTtlMinutes(), ChronoUnit.MINUTES);
    }

    private String sign(Map<String, Object> header, Map<String, Object> payload) {
        try {
            String headerPart = URL_ENCODER.encodeToString(objectMapper.writeValueAsBytes(header));
            String payloadPart = URL_ENCODER.encodeToString(objectMapper.writeValueAsBytes(payload));
            String unsigned = headerPart + "." + payloadPart;
            return unsigned + "." + hmacSha256(unsigned);
        } catch (Exception ex) {
            throw new IllegalStateException("Unable to create access token", ex);
        }
    }

    private Map<String, Object> readJson(String encoded) throws Exception {
        return objectMapper.readValue(URL_DECODER.decode(encoded), MAP_TYPE);
    }

    private String hmacSha256(String value) throws Exception {
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(
                properties.getSecurity().getJwt().getSecret().getBytes(StandardCharsets.UTF_8),
                "HmacSHA256"));
        return URL_ENCODER.encodeToString(mac.doFinal(value.getBytes(StandardCharsets.UTF_8)));
    }
}
