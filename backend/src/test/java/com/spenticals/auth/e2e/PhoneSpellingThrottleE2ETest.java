package com.spenticals.auth.e2e;

import static com.spenticals.auth.e2e.AuthApiHarness.PASSWORD;
import static com.spenticals.auth.e2e.AuthApiHarness.header;
import static com.spenticals.auth.e2e.AuthApiHarness.uniqueEmail;
import static org.assertj.core.api.Assertions.assertThat;

import java.net.http.HttpResponse;
import java.util.Map;
import java.util.concurrent.ThreadLocalRandom;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** INT-010: every spelling of one phone number shares the lockout, the OTP cooldown and the OTP (production defaults). */
class PhoneSpellingThrottleE2ETest {

    private static AuthApiHarness api;

    @BeforeAll
    static void init() throws Exception {
        api = AuthApiHarness.memoryStrict("--spenticals.security.login-throttle.max-failures-per-ip=1000000");
    }

    @AfterAll
    static void done() throws Exception {
        if (api != null) {
            api.close();
        }
    }

    private static String mobile() {
        return (6 + ThreadLocalRandom.current().nextInt(4)) + String.format("%09d", ThreadLocalRandom.current().nextLong(1_000_000_000L));
    }

    @Test
    @DisplayName("PH-API-11 the failed-login lock is shared by all spellings of a phone (10 attempts in total, then 429 for any spelling)")
    void lockoutSharedAcrossSpellings() {
        String m = mobile();
        api.register(uniqueEmail("ph11"), m, PASSWORD);
        String[] spellings = {m, "+91" + m, m.substring(0, 5) + " " + m.substring(5), "(" + m.substring(0, 5) + ")" + m.substring(5)};
        for (int i = 0; i < 10; i++) {
            assertThat(api.login(spellings[i % spellings.length], "Wrong-" + i).statusCode()).as("attempt " + (i + 1)).isEqualTo(401);
        }
        for (String s : spellings) {
            HttpResponse<String> r = api.login(s, PASSWORD);
            assertThat(r.statusCode()).as("spelling '" + s + "' -> " + r.body()).isEqualTo(429);
            assertThat(header(r, "Retry-After")).matches("\\d+");
        }
    }

    @Test
    @DisplayName("PH-API-12 the OTP resend cooldown and the code itself are shared by all spellings of a phone")
    void otpCooldownSharedAcrossSpellings() {
        String m = mobile();
        api.register(uniqueEmail("ph12"), m, PASSWORD);
        HttpResponse<String> first = api.post("/auth/otp/send", Map.of("destination", m));
        assertThat(first.statusCode()).isEqualTo(200);
        String otp = AuthApiHarness.data(first).path("devOtp").asText();
        for (String s : new String[] {"+91" + m, "+91 " + m.substring(0, 5) + "-" + m.substring(5), "(" + m.substring(0, 5) + ")" + m.substring(5)}) {
            assertThat(api.post("/auth/otp/send", Map.of("destination", s)).statusCode()).as(s).isEqualTo(429);
        }
        HttpResponse<String> v = api.post("/auth/otp/verify", Map.of("destination", "+91 " + m, "otp", otp));
        assertThat(v.statusCode()).as("code sent to one spelling verifies through another").isEqualTo(200);
    }
}
