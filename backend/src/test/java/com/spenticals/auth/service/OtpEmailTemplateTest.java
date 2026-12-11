package com.spenticals.auth.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import org.junit.jupiter.api.Test;

class OtpEmailTemplateTest {

    private static final Duration TTL = Duration.ofMinutes(10);

    @Test
    void verificationEmailHasCodeExpirySecurityNoticeInBothParts() {
        OtpEmailTemplate.Message m = OtpEmailTemplate.verification("482910", TTL);
        assertThat(m.subject()).isEqualTo("Your Spenticals verification code");
        for (String part : new String[] {m.text(), m.html()}) {
            assertThat(part).contains("482910").contains("10 minutes").contains("Never share this code");
            assertThat(part).contains("safely ignore");
        }
        assertThat(m.html()).contains("<html lang=\"en\"").contains("#6C2EFA").contains("Verify your email");
        assertThat(m.html()).contains("user-select:all"); // one click or tap selects the whole code
        assertThat(m.html()).contains("Your code is 482910. It expires in 10 minutes."); // inbox preview line
    }

    @Test
    void resetEmailSaysThePasswordIsUnchangedUntilTheCodeIsUsed() {
        OtpEmailTemplate.Message m = OtpEmailTemplate.passwordReset("135790", TTL);
        assertThat(m.subject()).isEqualTo("Your Spenticals password reset code");
        for (String part : new String[] {m.text(), m.html()}) {
            assertThat(part).contains("135790").contains("Your password has not been changed");
        }
        assertThat(m.html()).contains("Reset your password");
    }

    @Test
    void plainTextPartHasNoMarkupAndOnlyOneSixDigitNumber() {
        OtpEmailTemplate.Message m = OtpEmailTemplate.verification("482910", TTL);
        assertThat(m.text()).doesNotContain("<").doesNotContain("&amp;");
        assertThat(m.text().split("482910", -1)).hasSize(2); // the code appears exactly once
    }

    @Test
    void htmlIsSelfContainedAndSmall() {
        String html = OtpEmailTemplate.verification("482910", TTL).html();
        assertThat(html).doesNotContain("<img").doesNotContain("<script").doesNotContain("http://")
                .doesNotContain("https://").doesNotContain("<link");
        assertThat(html.getBytes(StandardCharsets.UTF_8).length).isLessThan(12_000); // Gmail clips messages at ~102 KB
    }

    @Test
    void anythingDynamicIsHtmlEscaped() {
        // the code is generated server-side (digits), but the template must never trust its input
        String html = OtpEmailTemplate.verification("<b>\"&'", TTL).html();
        assertThat(html).contains("&lt;b&gt;&quot;&amp;&#39;").doesNotContain("<b>\"");
    }

    /** Writes the rendered emails to target/email-previews so they can be opened in a browser. */
    @Test
    void writePreviews() throws Exception {
        Path dir = Path.of("target", "email-previews");
        Files.createDirectories(dir);
        OtpEmailTemplate.Message v = OtpEmailTemplate.verification("482910", TTL);
        OtpEmailTemplate.Message r = OtpEmailTemplate.passwordReset("135790", TTL);
        Files.writeString(dir.resolve("verification.html"), v.html());
        Files.writeString(dir.resolve("verification.txt"), v.text());
        Files.writeString(dir.resolve("reset.html"), r.html());
        Files.writeString(dir.resolve("reset.txt"), r.text());
        assertThat(dir.resolve("reset.html")).exists();
    }
}
