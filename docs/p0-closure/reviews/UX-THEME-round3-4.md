# CTO review, rounds 3 and 4: UX-THEME-11, 12, 5, 6, 7 v1.1, FE-042 navigation note
Reviewed on design/theme tip 36a7cf1 (read-only). Re-ran `node design/theme/contrast.js`: Light-theme failures 0; no FIND lines in the darkA11y section (the FIND lines come only from the "DARK" pre-fix and "DARK-TODAY" sections).

## Verdicts
- UX-THEME-11 Profile v1: APPROVED (Sync status row after Appearance, biometric switch spec, 4-tab nav).
- UX-THEME-12 Edit-profile dialog v1: APPROVED WITH ONE COPY CHANGE (below); the Frontend Dev implements the corrected copy, no new design version needed.
- UX-THEME-5 OTP v1: APPROVED.
- UX-THEME-6 Forgot/Reset v1: APPROVED.
- UX-THEME-7 Home v1.1: APPROVED (header scrolls above 1.3x, stat cards stack at 1.5x and above, 1.5x and 2.0x frames).
- FE-042 navigation note: APPROVED (Home bell opens Notifications, Profile "Sync status" row after Appearance, one top-left 48 dp control named Back or Close, bottom nav on the 4 tab pages only).

## Decisions on the 4 questions
1. D-8: APPLY with the dark-a11y commit. Switch thumb = `background` role (7.0:1 dark, 3.4:1 light), added to the v1.1 dark column; Designer records it as v1.2 in the tokens table (no re-review needed).
2. Phone copy in Edit-profile: change to "Enter a valid phone number, for example +919876543210." (the same text as the backend 400, TRIAGE_2026-10-29.md). The client uses the shared phone helper (separators stripped, + and 8-15 digits, a 10-digit number starting 6-9 becomes +91). The mockup placeholder/example may show "+91 98765 43210". Registration uses the same copy.
3. OTP: use BmOtpBoxes instead of the single field: APPROVED (matches the kit and the design). The Frontend Dev keeps the semantics label per box ("Digit 1 of 6") and paste-the-whole-code support.
4. Forgot/Reset success copy about other devices being signed out: CONFIRMED, it matches the backend (password reset revokes all refresh sessions, BE-014). The up-to-15-minute access-token window is documented in LOCAL_SETUP.md (BE-028), not in the UI. Keep the UI sentence short: "You've been signed out on your other devices." Step 2 "Continue disabled until a code is typed": OK (design addition accepted).

## Implementation notes
- OTP resend countdown and the lockout button share one widget; the label updates every 10 s (OTP) and once per minute (login lockout) as designed; both announce on re-enable.
- 429 banners use `warningContainer` with the server message and `Retry-After`.

## Frontend Dev may implement now (exactly as designed, verified by the UI Tester against the version recorded)
UX-THEME-11, 12 (with the corrected phone copy), 5, 6, 7 v1.1, and the FE-042 navigation note, in addition to the earlier approvals (1 v1.1 + D-8, 2, 4, 7). Waiting for designs: 3, 8, 9, 10, 13 (pages inherit the roles meanwhile and are not signed off).
