# UX-THEME-6: Forgot + Reset password (v1, In review)
File `ux-theme-6-forgot.html`. Roles only. Frames: step 1, step 1 with 429, step 2, step 3, invalid/expired token, success, text 1.3; dark and light.
- Layout: back button (48), amber badge, title, subtitle, BmStepIndicator (Identify, Token, New password), progressive fields, strength meter (as UX-THEME-4), primary action, Back to Login.
- Step 1 429: same banner + countdown components as UX-THEME-4/5 ("Too many reset requests. Try again in N minutes.").
- Errors: field error + banner "Reset token is invalid or has expired." (danger roles, icon, role alert).
- Success (new state): success badge (check), "Password updated", note "Password reset successfully." (successText + check, role status), single primary "Back to Login". Copy of the body line mentions other devices being signed out: confirm it matches the backend behaviour (BE decision) or drop that sentence.
- Step indicator: done/current brand + onBrand; upcoming field + textTertiary; labels accentText for current.
- Accessibility: pairs in tokens.md; targets 48 dp; announcements on success.
- Open questions: (1) success copy sentence about other devices; (2) Continue disabled in step 2 until a code is typed (design addition).

## Final (CTO round 3-4)
Success sentence: "You've been signed out on your other devices." (BE-014 revokes all sessions). Continue disabled until a code is typed: accepted.
