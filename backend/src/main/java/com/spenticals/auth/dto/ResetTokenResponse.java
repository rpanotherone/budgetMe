package com.spenticals.auth.dto;

/** Single-use token that authorises exactly one password reset; only issued after the emailed code was verified. */
public record ResetTokenResponse(String resetToken) {
}
