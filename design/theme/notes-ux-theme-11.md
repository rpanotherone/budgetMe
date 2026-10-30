# UX-THEME-11: Profile (v1, In review)
File `ux-theme-11-profile.html`. Roles only, no new role. Frames: default, unverified, signed out, text 1.3, 1024 wide; dark and light.
- Layout: gradient header (Edit, avatar ring, name, contact, pills), stats strip, Preferences (Currency, Notifications, Language, Appearance), Security (Change Password, Biometric switch), Sign Out, nav (Profile active). Components: BmButton, BmPill, BmCard, BmSettingsTile, BmBottomNav.
- Light decisions: icon tints from accent/success/amber/danger with icon colours accentText / success / amber / dangerText; stats strip on `card` + `border`; Sign Out danger button (dangerText 6.2:1 light).
- Switch: on = `success` track + `onBrand` thumb (position + shape also encode state); off = `field` + `borderStrong` + `textTertiary` thumb; whole 56 px tile is the target. NEW dark finding D-8: white thumb on #10B981 is 2.54:1 (needs 3:1); proposal for dark a11y: thumb = `background` role (7.0:1; light 3.4:1 passes too). Mockups show today's dark.
- Accessibility: switch semantics "Biometric Login, on"; Appearance row label "Appearance, System default" (UX-THEME-2); targets 48 dp; text 1.3 tested.
- Wide: 560 px column, `background` outside.
- Open question: apply D-8 (thumb = background) with the dark a11y commit?
