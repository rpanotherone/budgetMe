package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.data;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static com.spenticals.auth.e2e.AuthApiHarness.wrongOtp;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import java.util.Map;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;

/** Forgot password by email over HTTP: code -> verify -> reset token -> new password; phone OTP is deactivated. */
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
class PasswordResetOtpE2ETest {

    private AuthApiHarness api;

    @BeforeAll
    void init() throws Exception {
        // the harness opts in to phone OTP for its phone suites; this class tests the production default (off)
        api = AuthApiHarness.memory("--spenticals.security.otp-phone-enabled=false", "--spenticals.security.otp-max-attempts=3");
    }

    @AfterAll
    void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private String forgotOtp(String email) {
        return data(api.post("/auth/password/forgot", Map.of("destination", email))).path("devOtp").asText();
    }

    private HttpResponse<String> verify(String email, String code) {
        return api.post("/auth/password/forgot/verify", Map.of("destination", email, "otp", code));
    }

    @Test
    @DisplayName("emailed code -> reset token -> new password works, old one does not, token and code are single use")
    void fullFlow() {
        String email = uniqueEmail("pr1");
        api.register(email);
        String code = forgotOtp(email);
        assertThat(code).hasSize(6).containsOnlyDigits();

        HttpResponse<String> v = verify(email, code);
        assertThat(v.statusCode()).isEqualTo(200);
        String token = data(v).path("resetToken").asText();
        assertThat(token).isNotBlank();

        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "NewPassw0rd!x")).statusCode())
                .isEqualTo(200);
        assertThat(api.login(email, "NewPassw0rd!x").statusCode()).isEqualTo(200);
        assertThat(api.login(email, PASSWORD).statusCode()).isEqualTo(401);

        assertThat(api.post("/auth/password/reset", Map.of("resetToken", token, "newPassword", "Another1Passw0rd!")).statusCode())
                .isEqualTo(400);
        assertThat(verify(email, code).statusCode()).isEqualTo(400);
    }

    @Test
    @DisplayName("wrong code is 400 with one generic message, the code burns after max attempts, unknown email looks identical")
    void wrongCodesAndUnknownAccounts() {
        String email = uniqueEmail("pr2");
        api.register(email);
        String code = forgotOtp(email);
        String bad = wrongOtp(code);
        HttpResponse<String> first = verify(email, bad);
        assertThat(first.statusCode()).isEqualTo(400);
        verify(email, bad);
        verify(email, bad);
        assertThat(verify(email, code).statusCode()).as("burned after 3 failures").isEqualTo(400);

        HttpResponse<String> unknown = verify(uniqueEmail("pr2x"), bad);
        assertThat(unknown.statusCode()).isEqualTo(400);
        assertThat(unknown.body()).isEqualTo(first.body());
    }

    @Test
    @DisplayName("a registration OTP does not verify a password reset")
    void registrationOtpIsNotAResetCode() {
        String email = uniqueEmail("pr3");
        api.register(email);
        String registrationOtp = api.sendOtp(email);
        forgotOtp(email);
        if (!registrationOtp.equals(forgotOtp(email))) { // forgot twice: any single code is only 1e-6 likely to collide
            assertThat(verify(email, registrationOtp).statusCode()).isEqualTo(400);
        }
    }

    @Test
    @DisplayName("phone OTP is deactivated: otp/send by phone is 400 with an email hint; forgot by phone is the generic 200 with nothing issued")
    void phoneIsDeactivated() {
        HttpResponse<String> send = api.post("/auth/otp/send", Map.of("destination", "+919876543210"));
        assertThat(send.statusCode()).isEqualTo(400);
        assertThat(send.body()).contains("email");

        HttpResponse<String> forgot = api.post("/auth/password/forgot", Map.of("destination", "+919876543210"));
        assertThat(forgot.statusCode()).isEqualTo(200);
        assertThat(data(forgot).path("devOtp").isNull()).isTrue();
        assertThat(data(forgot).path("devResetToken").isNull()).isTrue();

        // email OTP still works
        assertThat(api.post("/auth/otp/send", Map.of("destination", uniqueEmail("pr4"))).statusCode()).isEqualTo(200);
    }
}
