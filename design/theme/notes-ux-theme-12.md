# UX-THEME-12: Edit-profile dialog (v1, In review)
File `ux-theme-12-edit-profile.html`. Roles only. Frames: default (focus), validation error, saving, save-failed snackbar, keyboard focus on Save, text 1.3, 1024; dark and light.
- Dialog `surfaceHigh`, radius `AppRadius.xl` 18 (Material default 28 today; shape change in both themes), padding 24, inset 40 x 24, scrim role, shadow role (light only visible). Title "Edit profile" 24 regular. Fields: floating-label TextField from InputDecorationTheme (field fill, borderStrong, radius 12, 56 min). Actions Cancel (textSecondary) and Save (accentText 700), 48 high.
- States: error = danger border + dangerText message with icon (role alert), e.g. "Enter a valid 10-digit phone number."; saving = both buttons disabled, spinner + "Saving...", not dismissible; failure = existing SnackBar (inverse: textPrimary fill, background text) "Couldn't update your profile. Check your connection and try again."
- Accessibility: dialog is a route scope labelled "Edit profile"; focus lands on the first field; Esc / Back / barrier close when not saving; focus ring focusRing 2 px; field labels are the accessible names; text 1.3 scrolls inside the dialog (max 92 % height).
- Wide: dialog 360 px centred (max 400).
- Open question: client-side phone validation copy above is new (current dialog has none): keep?

## Final (CTO round 3-4)
Phone error copy: "Enter a valid phone number, for example +919876543210." (same as the backend 400; registration uses the same copy). Mockup example value "+91 98765 43210".
