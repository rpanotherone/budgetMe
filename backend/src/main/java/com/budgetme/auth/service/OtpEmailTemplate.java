package com.budgetme.auth.service;

import java.time.Duration;

/** Plain-text OTP email. The code appears only in the body, which the mail service never logs. */
final class OtpEmailTemplate {

    static final String SUBJECT = "Your BudgetMe verification code";

    static final String RESET_SUBJECT = "Your BudgetMe password reset code";

    private OtpEmailTemplate() {
    }

    static String resetBody(String otp, Duration ttl) {
        return "Your BudgetMe password reset code is " + otp + "\n\n"
                + "It expires in " + ttl.toMinutes() + " minutes. If you did not request a password reset, ignore this email: "
                + "your password has not been changed.\n"
                + "Never share this code with anyone.\n";
    }

    static String body(String otp, Duration ttl) {
        return "Your BudgetMe verification code is " + otp + "\n\n"
                + "It expires in " + ttl.toMinutes() + " minutes. If you did not request it, you can ignore this email.\n"
                + "Never share this code with anyone.\n";
    }
}
