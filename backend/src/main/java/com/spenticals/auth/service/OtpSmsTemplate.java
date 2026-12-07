package com.spenticals.auth.service;

import java.time.Duration;

/** Short plain-text SMS bodies (one segment). The code is the only secret in them. */
final class OtpSmsTemplate {

    private OtpSmsTemplate() {
    }

    static String verification(String otp, Duration ttl) {
        return "Spenticals: " + otp + " is your verification code. Valid for " + ttl.toMinutes()
                + " min. Do not share it with anyone.";
    }

    static String passwordReset(String otp, Duration ttl) {
        return "Spenticals: " + otp + " is your password reset code. Valid for " + ttl.toMinutes()
                + " min. If you did not ask for it, ignore this message.";
    }
}
