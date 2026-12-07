package com.spenticals.common.text;

import com.spenticals.common.exception.BadRequestException;
import java.util.Optional;

/**
 * One phone-number rule for register, profile update and login-by-phone / OTP destinations. Separators (spaces, dashes,
 * parentheses, dots) are stripped; the rest must be ASCII digits with an optional leading {@code +}. Accepted:
 * E.164 ({@code +} followed by 8 to 15 digits) or a 10-digit Indian mobile number starting 6-9, which becomes
 * {@code +91XXXXXXXXXX}. Anything else (letters, Unicode digits, too short/long, no {@code +} with another length) is
 * invalid.
 */
public final class PhoneRules {

    public static final String INVALID_MESSAGE =
            "phone must be a number in international format (+ and 8-15 digits) or a 10-digit mobile number";

    private PhoneRules() {
    }

    /** Canonical form, or empty when {@code raw} is not a valid phone number. */
    public static Optional<String> tryNormalize(String raw) {
        if (raw == null) {
            return Optional.empty();
        }
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < raw.length(); i++) {
            char c = raw.charAt(i);
            if (c == ' ' || c == '-' || c == '(' || c == ')' || c == '.') {
                continue;
            }
            if (c == '+' && sb.length() == 0) {
                sb.append(c);
            } else if (c >= '0' && c <= '9') { // ASCII digits only: Unicode digits are rejected
                sb.append(c);
            } else {
                return Optional.empty();
            }
        }
        String s = sb.toString();
        if (s.startsWith("+")) {
            int digits = s.length() - 1;
            return digits >= 8 && digits <= 15 ? Optional.of(s) : Optional.empty();
        }
        if (s.length() == 10 && s.charAt(0) >= '6') {
            return Optional.of("+91" + s);
        }
        return Optional.empty();
    }

    /** Canonical form or a 400 with the friendly message. */
    public static String normalize(String raw) {
        return tryNormalize(raw).orElseThrow(() -> new BadRequestException(INVALID_MESSAGE));
    }
}
