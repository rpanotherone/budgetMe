package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.json;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import com.fasterxml.jackson.databind.JsonNode;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.text.Normalizer;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * BE-043 (passwords are limited to 72 UTF-8 BYTES, not characters) and BE-026 (name rules) end to end, plus the
 * control-character rules of BE-044. IDs PW-API-xx / NM-API-xx in docs/TEST_CASES_LOGIN_LOGOUT.md.
 */
class PasswordAndNameE2ETest {

    private static AuthApiHarness api;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memory();
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static int bytes(String s) {
        return s.getBytes(StandardCharsets.UTF_8).length;
    }

    private HttpResponse<String> registerRaw(String email, String password, String fullName) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("email", email);
        body.put("password", password);
        body.put("fullName", fullName);
        return api.post("/auth/register", body);
    }

    // ---- passwords: 72 bytes --------------------------------------------------------------------------------

    @Test
    @DisplayName("PW-API-01 ASCII: 72 chars (72 bytes) register + login; 73 chars -> 400 on register, nothing created")
    void asciiBoundary() {
        String ok = "Aa1!" + "x".repeat(68);
        assertThat(bytes(ok)).isEqualTo(72);
        String email = uniqueEmail("pw01");
        assertThat(registerRaw(email, ok, "Pw Tester").statusCode()).isEqualTo(201);
        assertThat(api.login(email, ok).statusCode()).isEqualTo(200);

        String tooLong = ok + "y";
        String email2 = uniqueEmail("pw01b");
        HttpResponse<String> r = registerRaw(email2, tooLong, "Pw Tester");
        assertThat(r.statusCode()).as(r.body()).isEqualTo(400);
        assertThat(json(r).path("message").asText()).isNotBlank();
        assertThat(r.body()).doesNotContain(tooLong);
        assertThat(api.login(email2, tooLong).statusCode()).as("no account was created").isEqualTo(401);
    }

    @Test
    @DisplayName("PW-API-02 multibyte boundaries (2-, 3- and 4-byte characters): exactly 72 bytes works, 73+ bytes is 400")
    void multibyteBoundaries() {
        record Case(String name, String unit, int okRepeat) {
        }
        for (Case c : List.of(new Case("2-byte e-acute", "é", 36), new Case("3-byte euro", "€", 24),
                new Case("4-byte emoji", "😀", 18))) {
            String ok = c.unit().repeat(c.okRepeat());
            assertThat(bytes(ok)).as(c.name()).isEqualTo(72);
            String email = uniqueEmail("pw02");
            assertThat(registerRaw(email, ok, "Pw Tester").statusCode()).as(c.name() + " 72 bytes").isEqualTo(201);
            assertThat(api.login(email, ok).statusCode()).as(c.name() + " login").isEqualTo(200);

            String over = c.unit().repeat(c.okRepeat() + 1);
            assertThat(bytes(over)).isGreaterThan(72);
            HttpResponse<String> r = registerRaw(uniqueEmail("pw02o"), over, "Pw Tester");
            assertThat(r.statusCode()).as(c.name() + " " + bytes(over) + " bytes -> " + r.body()).isEqualTo(400);
        }
        // 71 ASCII + one 2-byte char = 73 bytes with only 72 characters
        String mixed = "a".repeat(71) + "é";
        assertThat(mixed.length()).isEqualTo(72);
        assertThat(bytes(mixed)).isEqualTo(73);
        assertThat(registerRaw(uniqueEmail("pw02m"), mixed, "Pw Tester").statusCode()).isEqualTo(400);
        // a long password in characters but short in bytes cannot exist, 40 e-acute = 80 bytes
        assertThat(registerRaw(uniqueEmail("pw02l"), "é".repeat(40), "Pw Tester").statusCode()).isEqualTo(400);
    }

    @Test
    @DisplayName("PW-API-03 minimum length 8 (characters): 7 -> 400, 8 -> 201; 8 two-byte chars (16 bytes) is fine")
    void minimumLength() {
        assertThat(registerRaw(uniqueEmail("pw03"), "Abcd123", "Pw Tester").statusCode()).isEqualTo(400);
        assertThat(registerRaw(uniqueEmail("pw03"), "Abcd1234", "Pw Tester").statusCode()).isEqualTo(201);
        assertThat(registerRaw(uniqueEmail("pw03"), "é".repeat(8), "Pw Tester").statusCode()).isEqualTo(201);
    }

    @Test
    @DisplayName("PW-API-04 login with a >72-byte password is the generic 401 (same body as a wrong password), never 400/500")
    void longLoginPasswordIsGeneric401() {
        String email = uniqueEmail("pw04");
        api.register(email);
        HttpResponse<String> wrong = api.login(email, "Wrong-Password-1");
        for (String pw : List.of("A".repeat(73), "A".repeat(500), "€".repeat(25), "😀".repeat(19),
                "A".repeat(72) + "\u0000")) {
            HttpResponse<String> r = api.login(email, pw);
            assertThat(r.statusCode()).as("len " + pw.length()).isEqualTo(401);
            assertThat(r.body()).isEqualTo(wrong.body());
        }
        // BCrypt truncation must not let a prefix of the real password in: real password + junk beyond 72 bytes
        String prefix = "Aa1!" + "x".repeat(68);
        String e2 = uniqueEmail("pw04b");
        assertThat(registerRaw(e2, prefix, "Pw Tester").statusCode()).isEqualTo(201);
        assertThat(api.login(e2, prefix + "ignored-tail").statusCode()).as("no silent truncation").isEqualTo(401);
    }

    @Test
    @DisplayName("PW-API-05 password reset uses the same rule: 73 bytes -> 400 (token not consumed), 72 bytes works, sessions revoked")
    void resetPasswordByteLimit() {
        String email = uniqueEmail("pw05");
        JsonNode reg = api.register(email);
        String token = api.forgotToken(email);
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "€".repeat(25)))
                .statusCode()).isEqualTo(400);
        String newPw = "€".repeat(24);
        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", newPw)).statusCode())
                .as("same token still valid after a validation failure").isEqualTo(200);
        assertThat(api.login(email, newPw).statusCode()).isEqualTo(200);
        assertThat(api.refresh(reg.path("refreshToken").asText()).statusCode()).isEqualTo(401);
    }

    // ---- names (BE-026) -------------------------------------------------------------------------------------

    private HttpResponse<String> registerName(String fullName) {
        return registerRaw(uniqueEmail("nm"), "Password123!", fullName);
    }

    private String storedName(String email, String password) {
        JsonNode login = api.loginOk(email, password);
        return data(api.me(login.path("accessToken").asText())).path("fullName").asText();
    }

    @Test
    @DisplayName("NM-API-01 valid names are accepted and normalised: trimmed, NFC, non-Latin, emoji-only, punctuation")
    void acceptedNames() {
        record Case(String input, String expected) {
        }
        for (Case c : List.of(new Case("  Ada Lovelace  ", "Ada Lovelace"),
                new Case(" Ada ", "Ada"),
                new Case("José", "José"),
                new Case("José", "José"), // NFD input stored as NFC
                new Case("राहुल प्रजापति", null), // Devanagari
                new Case("张伟", "张伟"),
                new Case("😀", "😀"),
                new Case("O'Brien-Smith Jr.", "O'Brien-Smith Jr."),
                new Case("...", "..."))) {
            String email = uniqueEmail("nm01");
            HttpResponse<String> r = registerRaw(email, "Password123!", c.input());
            assertThat(r.statusCode()).as("name '" + c.input() + "' -> " + r.body()).isEqualTo(201);
            String stored = storedName(email, "Password123!");
            assertThat(Normalizer.isNormalized(stored, Normalizer.Form.NFC)).isTrue();
            if (c.expected() != null) {
                assertThat(stored).isEqualTo(c.expected());
            } else {
                assertThat(stored).isEqualTo(c.input());
            }
        }
    }

    @Test
    @DisplayName("NM-API-02 names made only of (invisible) spaces/format characters are 400: NBSP, em space, ideographic, ZWSP, BOM, empty")
    void blankLookingNamesRejected() {
        for (String n : List.of("", "   ", " ", " ", "　", "​", "﻿", "​  　",
                " ", "\t\n")) {
            HttpResponse<String> r = registerName(n);
            assertThat(r.statusCode()).as("name U+" + (n.isEmpty() ? "empty" : Integer.toHexString(n.codePointAt(0))) + " -> " + r.body())
                    .isEqualTo(400);
            assertThat(json(r).path("message").asText()).contains("fullName");
        }
        HttpResponse<String> missing = api.post("/auth/register", Map.of("email", uniqueEmail("nm02"), "password", "Password123!"));
        assertThat(missing.statusCode()).as("missing fullName").isEqualTo(400);
    }

    @Test
    @DisplayName("NM-API-03 length is 100 CODE POINTS after normalisation: 100 emoji ok, 101 -> 400, 100 letters ok, 101 -> 400")
    void codePointLimit() {
        assertThat(registerName("a".repeat(100)).statusCode()).isEqualTo(201);
        assertThat(registerName("a".repeat(101)).statusCode()).isEqualTo(400);
        String emoji100 = "😀".repeat(100); // 200 UTF-16 units, 100 code points
        assertThat(registerName(emoji100).statusCode()).isEqualTo(201);
        assertThat(registerName(emoji100 + "😀").statusCode()).isEqualTo(400);
        // length is measured AFTER stripping the edges
        assertThat(registerName("  " + "a".repeat(100) + "  ").statusCode()).isEqualTo(201);
        // 100 decomposed chars (e + combining acute = 2 code points each) normalise to 100 code points
        assertThat(registerName("é".repeat(100)).statusCode()).isEqualTo(201);
    }

    @Test
    @DisplayName("NM-API-04 interior control characters (NUL, newline, tab) are 400, never a 500")
    void interiorControlCharacters() {
        for (String n : List.of("Ada\u0000Lovelace", "Ada\nLovelace", "Ada\tLovelace", "Ada\u0007Lovelace")) {
            HttpResponse<String> r = registerName(n);
            assertThat(r.statusCode()).as("name with control char -> " + r.body()).isEqualTo(400);
        }
    }

    @Test
    @DisplayName("NM-API-05 PUT /users/me applies the same name rules and normalisation")
    void profileUpdateUsesSameRules() throws Exception {
        String email = uniqueEmail("nm05");
        JsonNode reg = api.register(email);
        String access = reg.path("accessToken").asText();
        for (String bad : List.of(" ", "​", "", "a".repeat(101), "Ada\u0000L")) {
            HttpResponse<String> r = api.raw("PUT", "/users/me", "application/json",
                    AuthApiHarness.JSON.writeValueAsString(Map.of("fullName", bad)), access);
            assertThat(r.statusCode()).as("update to bad name -> " + r.body()).isEqualTo(400);
        }
        HttpResponse<String> ok = api.raw("PUT", "/users/me", "application/json",
                AuthApiHarness.JSON.writeValueAsString(Map.of("fullName", "  José  ")), access);
        assertThat(ok.statusCode()).isEqualTo(200);
        assertThat(data(ok).path("fullName").asText()).isEqualTo("José");
        assertThat(data(api.me(access)).path("fullName").asText()).isEqualTo("José");
    }

    @Test
    @DisplayName("NM-API-06 control characters in e-mail / phone / destination / locale are 400 (register, OTP, forgot, profile)")
    void controlCharactersInOtherFields() throws Exception {
        assertThat(registerRaw("a\u0000b@example.com", "Password123!", "Ada").statusCode()).isEqualTo(400);
        Map<String, Object> phone = new LinkedHashMap<>();
        phone.put("email", uniqueEmail("nm06"));
        phone.put("password", "Password123!");
        phone.put("fullName", "Ada");
        phone.put("phone", "98\u000012345");
        assertThat(api.post("/auth/register", phone).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/otp/send", Map.of("destination", "a\u0000b")).statusCode()).isEqualTo(400);
        assertThat(api.post("/auth/otp/verify", Map.of("destination", "a\u0000b", "otp", "123456")).statusCode())
                .isEqualTo(400);
        assertThat(api.post("/auth/password/forgot", Map.of("destination", "a\nb@example.com")).statusCode())
                .isEqualTo(400);
        String access = api.register(uniqueEmail("nm06b")).path("accessToken").asText();
        assertThat(api.raw("PUT", "/users/me", "application/json",
                AuthApiHarness.JSON.writeValueAsString(Map.of("locale", "en\u0000IN")), access).statusCode())
                .isEqualTo(400);
    }
}
