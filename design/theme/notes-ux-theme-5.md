# UX-THEME-5: OTP page (v1, In review)
File `ux-theme-5-otp.html`. Roles only. Frames: request, sending, code entry with 30 s resend countdown, resend enabled, wrong code, expired, verifying, 429, text 1.3; dark and light.
- Reuses the UX-THEME-4 components exactly: the 429 banner (`warningContainer`, amberText border + timer icon) and the countdown button (`field` + `borderStrong` + `textSecondary`, timer icon, mm:ss tabular). Resend uses the same pattern as a text line.
- Resend: counting "Resend code in 0:30" (disabled style, label updated every 10 s); at 0 it becomes the link "Did not receive it? Resend" (accentText) and "You can resend the code now" is announced (polite). 429 on send/resend: banner "Too many OTP requests. Try again in 12 minutes." + "Try again in 11:48" (Retry-After); email stays; not treated as offline; re-enable announced "You can request a new code now".
- OTP boxes (BmOtpBoxes 42 x 48): empty field + borderStrong, filled brand tint + brand border, active amber border, error danger border + message "That code is incorrect. 2 attempts left." (role alert); expired "This code has expired. Request a new one."
- Verify disabled until 6 digits (aria-disabled); verifying shows spinner "Verifying...".
- Accessibility: all pairs in tokens.md; targets 48 dp; boxes announced as one 6-digit code field (each box labelled "Digit n of 6").
- Open question: the current code uses a single text field for the OTP; this design uses the existing BmOtpBoxes widget: OK?
