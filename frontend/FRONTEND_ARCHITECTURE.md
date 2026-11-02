# BudgetMe Frontend Architecture

Last updated: 2026-10-30 (branch feature/ui-functionality). Keep this file current when structure, routing, state,
networking, theming or conventions change.

Flutter app in `frontend/`, talking to the Spring Boot backend in `backend/`. Stack: Flutter, Riverpod, go_router, Dio,
flutter_secure_storage (tokens), shared_preferences (theme mode only), intl, flutter_svg.

## Layout

```text
lib/
  main.dart, app/            bootstrap (reads the saved theme mode before runApp), BudgetMeApp, router.dart
  core/
    config/                  --dart-define configuration (AppConfig)
    network/                 Dio + AuthInterceptor, ApiEndpoints, apiErrorMessage, Retry-After helpers
    security/                secure storage, token store
    formatting/money.dart    formatInr (the ONE money formatter)
    time/clock.dart          injectable clockProvider, greetingFor, date labels
    validation/validators.dart  email, phone, password (72 bytes), name rules shared with the server
    mock/mock_scenario.dart  ?mock=loading|empty|error|overBudget|data for mock-backed pages
    ui/coming_soon.dart      explicit "X is coming soon" handler
    theme/                   BmColors (roles), app_theme (builders), bm_text_styles, theme_mode_controller, app_colors (brand constants only)
    widgets/                 the widget kit (below)
  features/<feature>/        auth, users, home, transactions, budgets, categories, groups, ... (data/application/presentation)
```

## Startup, session, routing

`bootstrap()` loads the saved theme mode (never throws), then `runApp(ProviderScope(...))`. `routerProvider` (go_router)
uses a pure function `resolveRedirect()` (unit-tested in `test/app/router_*_test.dart`):

- Initial location `/splash`; while the session loads every route redirects to `/splash?from=<requested location>`
  and the target is restored afterwards (only in-app absolute paths are honoured).
- Default-deny: public paths are only `/`, `/register`, `/otp`, `/forgot-password`; everything else (including unknown
  paths) requires a session and sends signed-out users to onboarding (first run) or `/register`.
- Signed in on a public path goes to `/home`, or to the safe `?from=` target if present.
- **Direct `/register` (and `/register?mode=login`) intentionally skips onboarding (FE-029, accepted).** Onboarding is
  the splash -> onboarding -> register flow; a shared link or web deep link to `/register` means "register".
- Login mode lives in the URL: `/register?mode=login`. The register/login toggle uses `replace` (FE-015), so reload keeps
  the mode and Back does not step through toggles.
- Offline at startup with stored tokens: the session is KEPT, the login form shows a "Can't reach the server" banner with
  Retry, and the redirect carries the wanted page: `/register?mode=login&from=<page>` (FE-016); Retry or login then continues there.
- Web uses hash URLs (`/#/profile`); path URLs are ignored on purpose.
- Navigation: bottom-nav tabs use `go` (no back stack); detail screens use `push` so Back works. Four tab pages
  (Home, Plans, Txns, Profile) show `BmBottomNav`; its active tab is derived from the route. Every non-tab screen has one
  top-left 48 dp Back (or Close for Add Expense) control (FE-042). Groups, Categories, Loans, Investments, Reports,
  Export and Icon manager are deep-link-only until their modules ship.

## Networking

`dioProvider` (timeouts, JSON) + `AuthInterceptor`: attaches the bearer token, refreshes once (single flight, token
rotation) on 401, expires the session only when refresh is definitively rejected (400/401/403), keeps it on 5xx/network.
`RedactingLogInterceptor` redacts credentials and PII; logs are on only for `APP_ENV=local`, never in release.
Errors: always show `apiErrorMessage(error)` (friendly mapping of server validation messages), never `toString()`.

HTTP 429 (BE-042 login lockout, BE-029 OTP resend): `rateLimitWaitSeconds(error, fallback, max)` reads `Retry-After`
(fallback when missing, capped at 1 h). ONE shared component set in `core/widgets/feedback/bm_rate_limit.dart`
(`CooldownTimer`, `BmWarningBanner`, `BmCountdownButton`, spoken label rounded per minute or per 10 s, polite
announcement when re-enabled) serves the login lockout and the OTP resend. A 429 never clears the session and is never
shown as offline; typed input is kept.

## Theme (UX-THEME-1..13)

- `BmColors` (`core/theme/bm_colors.dart`) is a `ThemeExtension` of semantic roles; `BmColors.dark` and `.light` hold the
  approved token table (`design/theme/tokens.md`). Widgets read `context.bm.<role>` and `context.bmText.<style>`; a guard
  test bans `AppColors.` and `Color(0x` outside `core/theme`. `AppColors` keeps only the owner's brand constants.
- `buildDarkTheme()` / `buildLightTheme()` share `buildTheme()`. `themeModeProvider` (System default / Light / Dark)
  is persisted with shared_preferences (`budgetme.themeMode`), read before the first frame (verified on a clean release build; see the FE-065 note about stale plugin registrants on machines where `flutter pub get` fails); `web/index.html` pre-paints
  the page colour. Appearance row + bottom sheet in Profile > Preferences. Sign-out does not reset it.
- Contrast: `test/core/theme/contrast_test.dart` checks every text/boundary role pair for both themes (AA).
  `dark_goldens_test.dart` pins the dark renderings; regenerate only for an intended dark change.
- Glyph rule: icons on tinted tiles use `context.bm.glyph(tone)` (light uses the *Text role).
- Data colours use `BmTone` / `chartPalette` (first member `chartBlue`), not raw colours.

## Widget kit (`core/widgets`)

BmPage (width-capped Scaffold, `BmLayout.maxContentWidth` = 560), BmPageHeader, BmScreen (auth gradient page), BmButton,
BmComingSoonButton, BmTap/BmIconAction (>= 48 dp, semantics), BmCard, BmPill, BmTextField (error text, autofill, Enter
submits), BmOtpBoxes/BmOtpInput (paste a whole code), BmBottomNav, BmSettingsTile, BmStepIndicator, BmLogo,
Master* (shell, toggle, rows), states: BmEmptyState, BmErrorState, BmSkeleton/BmLoading (static with reduced motion),
`AsyncValueView<T>` (loading / error + retry / empty / data), feedback banners (BmErrorBanner live region,
BmWarningBanner).

Scaling: no global textScaler clamp. Pages scroll or wrap; above 1.3x (or on short screens) Home and Transactions
scroll as one page (`bmScrollWholePage`), stat cards stack at 1.5x.

## Money, dates, validation

`formatInr(amount)`: INR only, `₹`, Indian grouping (`₹1,25,000.50`), whole rupees show no decimals, paise show two,
negatives `−₹1,250`. Never print "Rs". Dates/greetings derive from `clockProvider` (inject in tests): morning
05:00-11:59, afternoon 12:00-16:59, evening 17:00-04:59. Validators mirror the server: email, phone (separators
stripped, `+` and 8-15 digits, 10-digit 6-9 becomes +91), password 8-100 characters and at most 72 UTF-8 bytes,
Unicode-aware names (100 code points, no control/invisible characters).

## Mock data and placeholders

FE-017 (real data per page) is deferred to each module. Home and Transactions run on mock repositories behind
providers (`dashboardProvider`, `transactionsProvider`); Add Expense saves to an in-memory `ExpenseDraftSink`
(`expenseDraftSinkProvider`) - swap the implementation when module 5 ships. Placeholder controls and their target modules:
`UI_PLACEHOLDERS.md`.

## How to add a screen / feature

1. `features/<f>/data` (repository + models), `application` (Riverpod notifier/provider), `presentation/pages`.
2. Endpoint paths in `core/network/api_endpoints.dart`; Dio only inside repositories.
3. Page = `BmPage` + `BmPageHeader` (back/close), data via `AsyncValueView`, money via `formatInr`, colours via `context.bm`.
4. Register a `GoRoute` in `app/router.dart` (protected automatically); add it to `test/app/router_matrix_test.dart`;
   use `push` for detail screens.
5. Labels and >= 48 dp targets on every control; add the page to `test/a11y/` (overflow matrix, tap targets).
6. No silent no-ops: wire the control or use `showComingSoon` and list it in `UI_PLACEHOLDERS.md`.

## Test conventions

`flutter analyze` and `flutter test` are run as separate commands (`flutter pub get` exits non-zero on Windows without
Developer Mode; harmless). Helpers in `test/support/`: `page_harness.dart` (`pumpAppPage` with a stub router, overrides,
`loadRoboto` real fonts from `FLUTTER_ROOT`, text scale, viewport), `auth_fakes.dart`. Suites: `test/app` (router),
`test/core` (formatting, time, theme, widgets), `test/features/*`, `test/a11y` (text scale, targets, overflow matrix),
`test/guards` (source rules), dark goldens in `test/core/theme/goldens`. UI Tester suites live in `test/ui` and `e2e-ui`.

## Known accepted limitations

These were raised by the UI testers and are accepted and documented rather than fixed in this phase.

- **FE-060, Edge Tab order on Flutter web.** In Microsoft Edge, Tab visits the name field twice and skips the email field. This is a Flutter web focus-traversal quirk in the browser engine; accepted and documented.
- **FE-053, "two inputs per field".** The second input a tester sees per field is Flutter web's accessibility placeholder (the semantics tree), not a duplicate control. Autofill hints are set on the fields.
- **FE-059, 32 px text buttons on desktop-density web.** Text buttons render at 32 px under Flutter's desktop visual density on web; accepted. Primary and icon actions keep the 48 dp target.
- **FE-058, Roboto fetched at runtime.** The web build fetches Roboto from fonts.gstatic.com at runtime (CanvasKit default). Bundling the font is deferred to module 17.
- **FE-065 (RESOLVED — environment, not an app bug).** The UI Tester saw "Couldn't save your choice" on a web release build. Root cause: on a machine where `flutter pub get` exits non-zero (Windows without Developer Mode, FE-028), `flutter build web` reuses a STALE generated `web_plugin_registrant.dart` (under `frontend/.dart_tool/flutter_build`) that lacks `SharedPreferencesPlugin`, so the storage plugin is never registered (console: `MissingPluginException … shared_preferences`). Fix/prevention: delete `frontend/.dart_tool/flutter_build` (or `flutter clean`) and rebuild; always do this after adding or upgrading a plugin dependency on such a machine. Verified fixed on a clean build (Light/Dark/System saved, survives reload, no wrong-theme flash).
- **FE-070 (fixed) and the two axe findings that remain on Home.** `scrollable-region-focusable` was flagged on the engine's scroll element (`flt-semantics[role=group]; overflow-y: scroll`, e.g. `#flt-semantic-node-46`), which nothing can merge into; the focusable "Home content" node was its parent. It is now the content wrapper inside the scroll view (a focusable descendant), and axe passes this rule. Still reported by axe, both from the Flutter engine and not influenceable from app code: `meta-viewport` on `meta[flt-viewport]` (the engine injects `user-scalable=no`, `maximum-scale=1.0`) and `region` on the individual `flt-semantics` text nodes (the engine does not emit landmark regions for content nodes).
- **FE-079 (not an app bug).** The OTP page shows the neutral line "If the account exists, a code was sent. Enter it above." only when the backend returns no `devOtp`. The default Spring profile is `local`, whose `application-local.yml` sets `expose-dev-codes: true` and overrides `EXPOSE_DEV_CODES=false`, so a local backend always returns `devOtp` and the dev card shows instead. Production-like check: run the backend with `SPRING_PROFILES_ACTIVE` set to a non-`local` profile. The expiry text is computed from the server value (`expiresInSeconds` = 600, "10 minutes"); the design's "5 minutes" is a sample.
