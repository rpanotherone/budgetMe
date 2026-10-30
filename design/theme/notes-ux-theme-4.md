# UX-THEME-4: Register / Login (v1, In review)

File: `ux-theme-4-auth.html` (390 px and 1024 px, dark and light side by side). Roles only, no new colour or role.

## Layout
`BmScreen` (page base `surface`), one scrolling column, padding 20: `BmLogo`, optional offline banner, title (22/800) + caption, fields (14 apart), optional strength meter (register), optional banner, primary button, ghost "Forgot Password" (login) or Terms/Privacy caption (register), mode switch link, "Use OTP instead". Components from the kit: BmLogo, BmTextField, BmButton, own banners.

## States shown (both themes)
Register: default/empty, inline errors + banner (strength Weak), loading. Login: default with focused field, wrong credentials, **lockout (BE-042)**, **offline at startup + Retry / Retrying**. Large text 1.3 (lockout) and 1024 wide (lockout).

## Lockout (BE-042) behaviour
- 429: banner in `warningContainer` (amber, not red: a throttle is not an error) with server text "Too many failed login attempts. Try again in N minutes." (`liveRegion`, announced once). Typed identifier and password stay; session never cleared; never shown as offline.
- Log In button becomes disabled "Try again in mm:ss" (from `Retry-After`; tabular digits; timer icon; `field` fill, `borderStrong` border, `textSecondary` label). Semantics label updates once per minute ("Log in. Try again in 14 minutes"); no per-second announcements. When it reaches 0: button returns to primary, announce "You can try logging in again" (polite). Same widget as the OTP resend countdown (UX-THEME-5).
- Copy: banner title "Too many failed login attempts." body "Try again in N minutes."; button "Try again in 14:32".

## Inline errors
Field: 1 px `danger` border + 12 px `dangerText` message with error icon (role alert). Banner `_AuthErrorBanner`: `danger` 12 % fill, `danger` 35 % border, `dangerText` 13/700. Copy examples: "Enter a valid email address.", "Password must be between 8 and 100 characters.", "Invalid email, phone or password."

## Accessibility
Every pair is in `tokens.md` (new pairs: dangerText on danger-12 % over page/card/gradient, amberText/onWarningContainer on warningContainer). Light: all pass. Errors and lockout carry an icon and text, not colour alone. Targets 48 dp (fields 48, buttons 48, links 48, eye 48 x 48, Retry 48). Focus: field `brand` 1.2 px today (v1.1: `focusRing` 2 px); buttons/links `focusRing` 2 px outline. Password field keeps show/hide tooltip.

## Responsive 360-1024
Single column; at 360 labels wrap, nothing clips (checked at text scale 1.3). Wide: content inside the 560 px column on `background`.

## Open questions
1. Lockout banner as amber `warningContainer` (not red): OK?
2. Wide screens keep the full 560 px column width for fields (no extra 440 px form cap): OK?
