package com.spenticals.auth.service;

import java.time.Duration;

/**
 * Transactional OTP emails: a branded, table-based HTML body (inline CSS, no remote images, so it renders the same in
 * Gmail, Outlook and Apple Mail and nothing is "blocked") plus a plain-text alternative for clients that prefer it.
 * The code only ever appears in the body, which the mail service never logs.
 */
final class OtpEmailTemplate {

    /** A rendered email: subject, plain-text part, HTML part. */
    record Message(String subject, String text, String html) {
    }

    // Brand palette (frontend/lib/core/theme/bm_colors.dart)
    private static final String PURPLE = "#6C2EFA";
    private static final String INK = "#0F0A1E";
    private static final String LAVENDER = "#A78BFA";
    private static final String AMBER = "#F59E0B";
    private static final String MUTED = "#6B7280";
    private static final String FONT =
            "-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif";

    private OtpEmailTemplate() {
    }

    /** Email address verification (sign-up). */
    static Message verification(String otp, Duration ttl) {
        long minutes = ttl.toMinutes();
        String subject = "Your Spenticals verification code";
        String intro = "Welcome to Spenticals! Enter this code in the app to verify your email address.";
        String ignore = "If you did not try to create or verify a Spenticals account, you can safely ignore this email.";
        return render(subject, "Verify your email", intro, otp, minutes, ignore);
    }

    /** Password reset. */
    static Message passwordReset(String otp, Duration ttl) {
        long minutes = ttl.toMinutes();
        String subject = "Your Spenticals password reset code";
        String intro = "We received a request to reset your Spenticals password. Enter this code in the app to continue.";
        String ignore = "If you did not request a password reset, ignore this email. Your password has not been changed "
                + "and your account is safe.";
        return render(subject, "Reset your password", intro, otp, minutes, ignore);
    }

    private static Message render(String subject, String heading, String intro, String otp, long minutes, String ignore) {
        String expiry = "This code expires in " + minutes + " minutes and can be used once.";
        String security = "Never share this code with anyone. Spenticals will never ask for it by phone, chat or email.";

        String text = "Spenticals\n"
                + "========\n\n"
                + heading + "\n\n"
                + intro + "\n\n"
                + "    Your code: " + otp + "\n\n"
                + expiry + "\n\n"
                + security + "\n\n"
                + ignore + "\n\n"
                + "--\n"
                + "Sent by Spenticals. This is an automated message, please do not reply.\n";

        String preheader = "Your code is " + otp + ". It expires in " + minutes + " minutes.";
        String html = "<!DOCTYPE html>\n"
                + "<html lang=\"en\">\n"
                + "<head>\n"
                + "<meta charset=\"utf-8\">\n"
                + "<meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">\n"
                + "<meta name=\"x-apple-disable-message-reformatting\">\n"
                + "<title>" + esc(subject) + "</title>\n"
                + "</head>\n"
                + "<body style=\"margin:0;padding:0;background:#F5F3FF;\">\n"
                // preheader: the inbox preview line; hidden in the body
                + "<div style=\"display:none;max-height:0;overflow:hidden;opacity:0;color:transparent;\">"
                + esc(preheader) + "</div>\n"
                + "<table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" "
                + "style=\"background:#F5F3FF;\"><tr><td align=\"center\" style=\"padding:32px 16px;\">\n"
                + "<table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" "
                + "style=\"max-width:520px;background:#FFFFFF;border-radius:16px;overflow:hidden;"
                + "border:1px solid #E9E5FB;\">\n"
                // brand header
                + "<tr><td style=\"background:" + INK + ";padding:24px 32px;\">"
                + "<span style=\"font-family:" + FONT + ";font-size:22px;font-weight:800;letter-spacing:-0.3px;"
                + "color:#FFFFFF;\">Spent</span>"
                + "<span style=\"font-family:" + FONT + ";font-size:22px;font-weight:800;letter-spacing:-0.3px;"
                + "color:" + LAVENDER + ";\">icals</span></td></tr>\n"
                + "<tr><td style=\"height:4px;background:" + PURPLE + ";font-size:0;line-height:0;\">&nbsp;</td></tr>\n"
                // body
                + "<tr><td style=\"padding:32px 32px 8px 32px;font-family:" + FONT + ";color:" + INK + ";\">\n"
                + "<h1 style=\"margin:0 0 12px 0;font-size:22px;line-height:28px;font-weight:700;color:" + INK + ";\">"
                + esc(heading) + "</h1>\n"
                + "<p style=\"margin:0 0 24px 0;font-size:15px;line-height:24px;color:#374151;\">" + esc(intro) + "</p>\n"
                // the code
                + "<table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\"><tr>"
                + "<td align=\"center\" style=\"background:#F3F0FF;border:1px solid #DDD6FE;border-radius:12px;"
                + "padding:20px 8px;\">"
                + "<div style=\"font-family:" + FONT + ";font-size:12px;line-height:16px;letter-spacing:1px;"
                + "text-transform:uppercase;color:" + MUTED + ";margin-bottom:8px;\">Your verification code</div>"
                // the code looks like a button; email clients run no script, so pressing it selects rather than copies
                + "<div style=\"display:inline-block;background:" + PURPLE + ";border-radius:10px;"
                + "padding:12px 14px 12px 24px;cursor:pointer;-webkit-user-select:all;user-select:all;"
                + "font-family:'SFMono-Regular',Consolas,'Liberation Mono',Menlo,monospace;font-size:32px;"
                + "line-height:40px;font-weight:700;letter-spacing:10px;color:#FFFFFF;\">" + esc(otp) + "</div>"
                + "<div style=\"font-family:" + FONT + ";font-size:12px;line-height:16px;color:" + MUTED + ";"
                + "margin-top:10px;\">Select the code to copy it</div>"
                + "</td></tr></table>\n"
                + "<p style=\"margin:20px 0 0 0;font-size:14px;line-height:22px;color:#374151;\">" + esc(expiry) + "</p>\n"
                // security notice
                + "<table role=\"presentation\" width=\"100%\" cellpadding=\"0\" cellspacing=\"0\" border=\"0\" "
                + "style=\"margin-top:24px;\"><tr>"
                + "<td style=\"background:#FFFBEB;border-left:4px solid " + AMBER + ";border-radius:6px;padding:12px 16px;"
                + "font-family:" + FONT + ";font-size:13px;line-height:20px;color:#78350F;\">"
                + "<strong>Keep it private.</strong> " + esc(security) + "</td></tr></table>\n"
                + "<p style=\"margin:24px 0 0 0;font-size:13px;line-height:20px;color:" + MUTED + ";\">" + esc(ignore)
                + "</p>\n"
                + "</td></tr>\n"
                // footer
                + "<tr><td style=\"padding:24px 32px 28px 32px;font-family:" + FONT + ";\">"
                + "<div style=\"border-top:1px solid #EEEAFB;padding-top:16px;font-size:12px;line-height:18px;"
                + "color:#9CA3AF;\">Sent by Spenticals. This is an automated message, please do not reply.</div>"
                + "</td></tr>\n"
                + "</table>\n"
                + "</td></tr></table>\n"
                + "</body>\n</html>\n";
        return new Message(subject, text, html);
    }

    private static String esc(String s) {
        StringBuilder out = new StringBuilder(s.length() + 16);
        for (char c : s.toCharArray()) {
            switch (c) {
                case '&' -> out.append("&amp;");
                case '<' -> out.append("&lt;");
                case '>' -> out.append("&gt;");
                case '"' -> out.append("&quot;");
                case '\'' -> out.append("&#39;");
                default -> out.append(c);
            }
        }
        return out.toString();
    }
}
