# Light Theme + Theme Toggle - CTO Design Decisions (2026-10-13)

Closes FE-024 (no light theme/toggle) and FE-025 (misnamed alias). Owner decisions that bind this work: dark theme exists and must keep working; light theme + toggle are added; brand colours #6C2EFA, #0F0A1E, #F59E0B, #A78BFA change only with owner approval.

## 1. Current state (audited from the code)
- `core/theme/app_colors.dart`: a static class `AppColors` of CONST colours, dark-only: brand #6C2EFA, brandDeep #4F46E5, lavender #A78BFA, amber #F59E0B, danger #EF4444, success #10B981, midnight #0F0A1E, surface #1A1030, surfaceHigh #251840, text white / 70% / 45% white, border 12% white, field 10% white, card 8% white, cardHigh 13% white.
- `core/theme/app_theme.dart`: `buildSpenticalsTheme()` is dark (ColorScheme.fromSeed dark, scaffold midnight, input decoration).
- `app/theme.dart`: `buildLightTheme()` just returns the dark theme (FE-025). `SpenticalsApp` passes it as `theme` and has no `darkTheme`/`themeMode`.
- 32 files reference `AppColors`/raw colours (about 326 `AppColors.` uses and 40 raw `Color(0x...)` literals in features/core widgets, e.g. the `BmScreen` gradient `Color(0xFF2A0F6E)`). White-alpha tokens (card/border/field) are meaningless on a light background, so the tokens must become roles, not constants.

## 2. Decision: semantic colour roles in a `ThemeExtension`, plus a normal `ColorScheme`
- Add `BmColors extends ThemeExtension<BmColors>` in `core/theme/bm_colors.dart` with ROLES (names, not values): `background`, `backgroundGradientStart`, `backgroundGradientEnd`, `surface`, `surfaceHigh`, `card`, `cardHigh`, `field`, `border`, `borderStrong`, `textPrimary`, `textSecondary`, `textTertiary`, `onBrand`, `brand`, `brandDeep`, `accent` (lavender role), `accentText` (accent usable as text on this theme), `amber`, `amberText`, `success`, `successText`, `danger`, `dangerText`, `overlay/scrim`, `shadow`, `chartPalette` (list, for module 6/9; reserved). Implements `copyWith` and `lerp` (theme animation).
- Two instances: `BmColors.dark` (values = EXACTLY today's AppColors values, so dark pixels do not change) and `BmColors.light` (designed by the Designer, approved by the CTO).
- Access: `context.bm` extension (`Theme.of(context).extension<BmColors>()!`). Widgets in `core/widgets` and all pages read `context.bm.card` etc.
- Also build a proper `ColorScheme` per theme (explicit, NOT `fromSeed` for the roles that matter: primary=brand, onPrimary=onBrand, surface, onSurface, error=danger, outline=border) so Material widgets (dialogs, date pickers, switches, SnackBars, text selection) inherit correctly. `ThemeData` per brightness is built by one function `buildTheme(BmColors, ColorScheme, Brightness)` so dark and light share all shape/typography/input rules; only colours differ.
- Files: `core/theme/bm_colors.dart`, `core/theme/app_theme.dart` exports `buildDarkTheme()` and `buildLightTheme()` (real), `core/theme/theme_mode_controller.dart`. `app/theme.dart` is deleted. `AppColors` stays ONLY as the home of the brand constants (brand, brandDeep, lavender, amber, midnight) that the owner fixed, used inside `BmColors` definitions and nowhere in widgets (an analyzer lint/grep test enforces: no `AppColors.` or `Color(0x` outside `core/theme/`, with a short allow-list for the brand logo painter).

Rejected: (a) only `ColorScheme` - lacks card/field/border/tertiary-text roles; abusing `surfaceContainer*` makes the mapping implicit and fragile. (b) Two `AppColors` classes + ternaries in widgets - duplicates logic in 32 files. (c) Replacing white-alpha with `Colors.white.withOpacity` on light - wrong colours, not accessible. (d) `fromSeed` light scheme - generates off-brand tonal colours, not what the Designer specifies.

## 3. Migration approach (no big-bang, no visual change in dark)
Order matters; each step keeps `flutter test` green and dark pixel-identical:
1. Add `BmColors` + dark instance equal to today's tokens; register on the dark theme; add `context.bm`.
2. Migrate `core/widgets/*` first (BmScreen, BmCard, BmButton, BmTextField, BmOtpBoxes, BmBottomNav, BmPill, BmSettingsTile, BmStepIndicator, BmLogo, master widgets), including gradients: `BmScreen` gradient becomes `backgroundGradientStart/End` roles (dark values stay #2A0F6E to #0F0A1E).
3. Migrate pages feature by feature (auth, onboarding, splash, home, transactions, budgets, profile, master pages): replace `AppColors.x` with `context.bm.x`, raw `Color(0x...)` with roles; where a raw colour has no role, add a role (do not inline).
4. Move to the two real ThemeData builders, delete the `app/theme.dart` alias (FE-025), turn on the grep/lint guard.
5. Only then add the light instance (values from the approved UX-THEME-1 token table) and the toggle.
Dark goldens are not used; instead a widget test per core widget renders in both themes and a theme test checks every role pair for AA contrast (section 7).
Status-bar/system chrome: `SystemUiOverlayStyle` set per brightness via `AnnotatedRegion` in `BmScreen`/app builder (dark icons on light).

## 4. Mode, toggle, default
- `ThemeMode` values: `system` (DEFAULT), `light`, `dark`. First launch follows the device (Android/iOS setting; web `prefers-color-scheme`, which Flutter web exposes through `MediaQuery.platformBrightness`, live-updating).
- `MaterialApp.router(theme: buildLightTheme(), darkTheme: buildDarkTheme(), themeMode: ref.watch(themeModeProvider))`. `themeModeProvider` is a Riverpod `NotifierProvider<ThemeModeController, ThemeMode>`.
- Toggle location: Profile page > Settings list, a new row "Appearance" (value text: "System default", "Light" or "Dark") opening a bottom sheet with three radio rows (System default, Light, Dark) and a preview swatch; selecting applies instantly (animated) and persists. A quick sun/moon icon button is NOT added to app bars (clutter; the Designer may propose it for the Home header only if it fits; default no).
- Accessibility: radio group semantics, labels "Appearance, System default" etc., 48 dp targets, selected state not conveyed by colour alone (check mark).
- The pre-login screens (onboarding/login) follow the same mode; no separate setting. Sign-out does NOT reset the preference (it is a device preference).

## 5. Persistence: `shared_preferences` (decision)
- Pick `shared_preferences` (official flutter.dev package; new dependency, the only one in this work) key `spenticals.themeMode` = `system|light|dark`.
- Why not `flutter_secure_storage` (already used for tokens): the value is not a secret; secure storage is slow-ish on Android (Keystore) and on web is async-only and heavier, and we must read the value BEFORE the first frame. Mixing a UI preference into the token store also complicates logout clearing (`deleteAll`) and tests.
- Why not server-side profile: no schema/endpoint, and the choice must work before login. Syncing to the profile may be revisited with module 16 (extras); noted, not built.
- Why not in-memory only: loses the choice on restart.
- No flash of the wrong theme at startup: `bootstrap.dart` awaits `SharedPreferences.getInstance()` BEFORE `runApp`, reads the mode, and overrides `initialThemeModeProvider` in the `ProviderScope`; the first frame already has the right theme. On read failure (exception) fall back to `system` and continue (try/catch, never block startup).
- Web: Flutter's canvas appears after JS/wasm loads, so `web/index.html` gets a tiny inline script that sets `document.body.style.background` before Flutter starts: from `localStorage['flutter.spenticals.themeMode']` (shared_preferences web stores strings JSON-encoded under the `flutter.` prefix, e.g. `"dark"` with quotes; the script must `JSON.parse` defensively) else from `matchMedia('(prefers-color-scheme: dark)')`; colours = the dark/light `background` role hex from the approved token table; also set `<meta name="theme-color">` and `color-scheme`. The existing splash/loader in index.html uses the same colours.
- Tests: controller (default system; set/persist/restore; garbage stored value -> system); widget test that toggling changes `Theme.of(context).brightness`; startup test with a pre-seeded `SharedPreferences.setMockInitialValues`.

## 6. Colour decisions and brand constraint
- Brand colours stay EXACTLY: #6C2EFA, #0F0A1E, #F59E0B, #A78BFA. No hex change is proposed. Light theme `brand` = #6C2EFA (white text on it = 6.17:1, passes AA for text); light `background` is a near-white tinted toward lavender (Designer proposes, starting suggestion #F7F5FF); the dark midnight #0F0A1E is used in light only for primary TEXT (contrast with white-ish backgrounds is about 18:1).
- Known light-theme problems (computed by the CTO; the Designer must verify): lavender #A78BFA on white is about 2.7:1 and amber #F59E0B on white is about 2.1:1, so they FAIL as text on light surfaces. Solution that does not change the brand: keep them as fills, chart colours and icons (3:1 non-text is required for meaningful graphics: lavender/amber on white do not meet 3:1 either, so any meaningful icon or progress fill needs an outline or a darker companion), and add DERIVED text companions `accentText`, `amberText` (suggestion #B45309, 5.0:1 on white), `successText` (#047857, 5.5:1), `dangerText` (#B91C1C, 6.5:1). Derived darker shades for text are not a brand change, but each is listed in the token table with the label "derived" so the owner can see them.
- Dark theme: brand #6C2EFA on #0F0A1E is about 3.1:1 (fine for UI components at 3:1, NOT for small text); do not use brand as text colour in dark: use lavender (about 7:1 on midnight). Existing dark pairs stay; the Designer's token table reports every dark pair too, and any dark pair below AA is listed as a finding, not silently changed.
- If the Designer finds that no derived shade can keep brand identity in light (for example the primary button), the Designer MUST NOT change a brand hex: mark `OWNER DECISION PENDING (default: keep brand hex, add derived shades)` in the review row and the notes.

## 7. Contrast and quality requirements
- WCAG 2.2 AA: text >= 4.5:1 (large text 18 pt or 14 pt bold >= 3:1); UI component boundaries and meaningful icons >= 3:1; focus indicator >= 3:1 and visible; disabled controls exempt but must be visibly different and not rely on colour only.
- Every role pair that is used (textPrimary/secondary/tertiary on background/surface/card/field; onBrand on brand; accentText, amberText, successText, dangerText on surface/card; placeholder/hint on field; border on background) is listed in the token table with the computed ratio; a Flutter unit test recomputes the ratios from `BmColors.dark/light` and fails below the threshold (tests live in `test/core/theme/`). Alpha colours (card/field/border/tertiary text) are composited over their actual background before measuring.
- Dark theme must pass all existing tests unchanged.
- Verify at 1x and with large text (textScale 1.3) and in Windows high contrast is out of scope (note only).
- Focus ring, hover/pressed states exist for both themes (web).

## 8. Who does what
- Designer: UX-THEME-1..13 per THEME_DESIGNER_BRIEF.md; CTO approves. Frontend builds steps 1-4 of section 3 immediately (no design dependency, dark unchanged), and steps 5+ only against APPROVED designs. UI Tester verifies light/dark/toggle, persistence, no flash (web reload with stored mode), AA, and that dark is unchanged. Backend is not involved.
- Merge: sixth in the P0 merge order (CTO_DECISIONS.md section h); the non-visual refactor (steps 1-4) can merge with the frontend branch (4th) as long as dark is pixel-identical.
