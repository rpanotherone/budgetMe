# P0 final closure review (CTO), v_0.0.1 @ 45f9392

Scope: everything merged since `p0-complete` (321a016) up to 45f9392 (`git log --first-parent`: backend closure 0176677, login/logout suites f0bd470, CORS 3425e05, frontend 0ca5f47, Plans-tab decision 493033b, conformance 45f9392).
Method: read-only review of code, tests, tracker and docs. I did not run Flutter or Maven; test bodies were read for the tests named below. Verdict classes: CLOSED, CLOSED-UNVERIFIED-IN-BROWSER (CUIB), ACCEPTED, DEFERRED, OPEN.

Evidence caveat: the UI Tester's verdicts (`test/ui:docs/UI_DESIGN_CONFORMANCE.md`) were taken on `feature/ui-functionality` 50b5c42 + backend f0bd470. Every frontend fix made after that point (FE-061..075, UX-THEME-9/10/13, glyph tone, FE-053/054 re-check) has NO independent verification yet. `test/ui` (its `e2e-ui` Playwright specs, UI_TEST_REPORT, FE-040..075 tracker rows) is not merged into v_0.0.1. Dev real-browser proofs are not stored in the repo (only commit messages), so I treat them as unavailable.

## 1. Per-bug verification matrix

### 1a. Backend and integration (fix commits 8dee164, b25f6b2, 1d081f4, 8e2b1c2, fe22a97, 4e0ebba, f9fcee8; suites 535ccce, 42e89fe, ac78b35, 10339fd)

| ID | Fix | Tests (read) | Independent verification | Verdict |
|----|-----|--------------|--------------------------|---------|
| BE-023 | fe22a97 real-Redis tests | `RedisScriptsRealRedisTest` (create, revoke-all, attempt counter, compare-and-delete, cooldown, throttle on real Redis), `AuthRealRedisE2ETest.sessionLifecycleOnRealRedis`, `concurrentRefreshOneWinner` | Skipped unless `SPENTICALS_TEST_REDIS_URL` is set; Auth Tester ran them | CLOSED (gate: run with `SPENTICALS_TEST_REQUIRE_REDIS=true`) |
| BE-024 | 8dee164 TYPE-checked scripts, token restored on store failure, 503 | `RedisScriptsRealRedisTest.corruptedIndexGives503OutcomesWithoutStrayKeysAndResetTokenSurvives`, `createWithWrongTypeIndexFailsBeforeAnyWrite`, `AuthRealRedisE2ETest.corruptedIndexGives503NotFiveHundred` | Auth Tester suites | CLOSED |
| BE-025 | docs only (4e0ebba) | n/a | LOCAL_SETUP.md L149-151 present | ACCEPTED (CTO_DECISIONS b) |
| BE-026 | 8dee164 `NameRules` (Unicode-aware, NFC, code points) | `NameRulesTest.rejectsNamesWithoutAnyVisibleCharacter`, `PasswordAndNameE2ETest.blankLookingNamesRejected`, `profileUpdateUsesSameRules`; FE validator test (names) | Auth Tester | CLOSED |
| BE-028 | docs | LOCAL_SETUP.md L156 | n/a | ACCEPTED (CTO_DECISIONS b) |
| BE-029 | 8dee164 30 s per-destination cooldown, 429 + Retry-After | `OtpResendCooldownE2ETest` (secondSendBlocked, pendingOtpSurvivesBlockedResend, normalisationCannotBypass, sameResponseForKnownAndUnknown, concurrentResends, forgotPasswordUnaffected), `OtpResendCooldownTest`, `OtpResendCooldownRedisE2ETest` | Auth Tester; UI Tester saw the countdown against the real backend | CLOSED (tracker row still says "OWNER DECISION PENDING"; default 30 s, configurable: owner confirms, not a code gap) |
| BE-030 | docs | LOCAL_SETUP.md L161 | n/a | ACCEPTED |
| BE-040 | b25f6b2 | `LoginE2ETest.bannedUserCannotRefresh` LI-API-26 (asserts 401 + message, and that a second session is revoked) | Auth Tester re-verified | CLOSED |
| BE-041 | b25f6b2 | `LoginE2ETest.otpDoesNotBypassAccountStatus` LI-API-22 | Auth Tester | CLOSED |
| BE-042 | 8dee164 `LoginThrottle` 10/50/100 per 15 min, fail closed | `LoginLockoutE2ETest` (eleventhAttemptIsLocked asserts 429, JSON, Retry-After 1..900, no leakage; correctPasswordRefusedDuringLock; successResetsPairCounter; lockIsIdenticalForUnknownInactiveAndKnown; concurrentGuessesAreCappedAtTheLimit), `LoginThrottleTest`, `LoginLockoutRedisE2ETest` | Auth Tester | CLOSED |
| BE-043 | 8dee164 72-byte rule | `PasswordAndNameE2ETest.asciiBoundary/multibyteBoundaries/longLoginPasswordIsGeneric401/resetPasswordByteLimit`, `LoginE2ETest.overlongPasswordAtRegister` | Auth Tester | CLOSED |
| BE-044 | 8dee164 control characters | `LoginE2ETest.nulByteInUsername` LI-API-11b, `PasswordAndNameE2ETest.interiorControlCharacters/controlCharactersInOtherFields` | Auth Tester | CLOSED |
| BE-045 | 8dee164 `/users/me` 401 for non-ACTIVE (CTO addendum) | `LoginE2ETest.bannedUsersAccessTokenIsRejected` LI-API-27 (401 for BANNED and INACTIVE, reactivated works) | Auth Tester | CLOSED (LOCAL_SETUP.md L164 documents the residual window on endpoints that do not load the row) |
| BE-046 | 1d081f4 length checked after normalisation (raw cap 64, destination 254) | `PhoneE2ETest.longSpellingsAreNormalisedNotSizeRejected` PH-API-13, `destinationRawCap`, `lengthBoundaries` | Auth Tester re-verified | CLOSED |
| BE-070 | b25f6b2 one BCrypt compare on every failing path | `LoginTimingParityTest` (call count, not wall clock), `PhoneE2ETest.loginTimingParity` | Auth Tester | CLOSED (call-count method accepted; no BE-070 row in the v_0.0.1 tracker, add one) |
| INT-010 | b25f6b2 shared `PhoneRules` (E.164 / +91, login by phone, legacy lookup); FE validator 6c81f1f | `PhoneRulesTest`, `PhoneE2ETest` (spellingsOfOneNumberConflict, loginBySpellings, legacyStoredPhones, otpAndForgotBySpelling, rejectedRegisterCreatesNothing), FE `login_lockout_test` "validators: phone" | Auth Tester; UI Tester FE-057 VERIFIED | CLOSED |
| INT-011 | 8e2b1c2 409 via pre-check + unique-constraint race | `PhoneE2ETest.concurrentDuplicateRegisters`, `profilePhoneUpdate` | Auth Tester | CLOSED |

### 1b. Frontend, original P0 scope FE-013..FE-029

| ID | Fix | Tests (read) | Verification | Verdict |
|----|-----|--------------|--------------|---------|
| FE-013 | 02cd052 | `nav_layout_test` "Transactions FAB pushes /add-expense (FE-013)" | UI Tester VERIFIED (UI-N8) | CLOSED |
| FE-014 | b8c7e42 | `profile_edit_validation_test` "blank name: inline error, dialog stays open, no server call" | UI Tester VERIFIED (browser probe) | CLOSED |
| FE-015 | b8c7e42 | `register_mode_route_test` "toggle updates the URL with replace", "reload on the login URL keeps login mode" | UI Tester VERIFIED | CLOSED |
| FE-016 | b8c7e42 | `router_deeplink_test` group FE-016 | UI Tester VERIFIED | CLOSED |
| FE-018 | 7bc1ca8, b2d1bf8 coming-soon handlers, local state | `source_guards_test` "no silent no-op handlers", `placeholders_test` (Categories, Export switches, Icon manager, Profile rows) | UI Tester PARTLY FIXED ("See all transactions", Edit allocation, some pickers); no re-sweep (UI-N12 skipped) | CUIB |
| FE-019 | 9af764a, 2753db5 | `add_expense_test` (validators, save/sink, failing sink, unsaved-changes, UX-THEME-9 states) | UI Tester VERIFIED (form). Submit goes to a local sink; real persistence is module 5 / BE-031 (deferred) | CLOSED (form scope) |
| FE-020 | 1a73f2c, 02cd052 | `states_test`, `home_transactions_states_test` (loading, empty, error + Retry) | UI Tester PARTLY (needs mock failures; `?mock=` is ignored in release by design) | CUIB (widget evidence only; accepted for non-auth pages per module scope) |
| FE-021 | 1a73f2c | `money_test`, `clock_test`, `home_greeting_test`, `source_guards_test` (no "Rs", no fixed years) | UI Tester saw Indian grouping and relative dates | CLOSED |
| FE-022 | 1a73f2c | `nav_layout_test` "@1024px is capped at 560 and centred" | UI Tester VERIFIED at 1440 | CLOSED |
| FE-023 | 6b7511f + a11y baseline | `contrast_test` (both themes), `a11y_baseline_test` (tap targets and labels) | UI Tester VERIFIED (axe clean except FE-063/070, since fixed) | CLOSED (final axe pass in gate) |
| FE-025 | f6de157 | `source_guards_test` "old app/theme.dart alias is gone", `theme_mode_test` "both builders carry their BmColors extension" | UI Tester VERIFIED | CLOSED |
| FE-029 | b8c7e42 docs | `router_deeplink_test` group FE-029 pins the behaviour | n/a | ACCEPTED (documented) |

### 1c. UI Tester rows FE-040..FE-075 (fixes on v_0.0.1)

| ID | Fix | Tests (read) | Verification | Verdict |
|----|-----|--------------|--------------|---------|
| FE-040/041/043/044/045 | 214f978 | `overflow_matrix_test` (12 pages x 6 viewports incl. landscape, 1.3x, 2.0x), `a11y_baseline_test` "no overflow" | UI Tester VERIFIED at 50b5c42 (later page redesigns are covered by the matrix on the final suite) | CLOSED (5 rows) |
| FE-042 | ac9071d, 190d00a | `a11y_controls_test` group FE-042, `nav_layout_test` entry points | UI Tester PARTLY (nav, Home bell and Profile Sync entries ok; FE-061 outstanding) | CUIB |
| FE-046 | ac9071d | `a11y_controls_test` "FE-046: bottom nav items are buttons, >= 44 dp, named" | UI Tester VERIFIED | CLOSED |
| FE-047 | ac9071d | `a11y_controls_test`, `a11y_baseline_test` "tap targets >= 48dp and labelled" | UI Tester VERIFIED | CLOSED |
| FE-048 | 6c81f1f | `login_lockout_test` "validators: email" | UI Tester VERIFIED | CLOSED |
| FE-049/050/051 | 6b7511f | `contrast_test` (borderStrong, accentText nav, textTertiary, both themes) | UI Tester VERIFIED | CLOSED (3 rows) |
| FE-052 | 6c81f1f | `login_lockout_test` "double tap submits once" | UI Tester VERIFIED (UI-F7) | CLOSED |
| FE-053 | 6c81f1f hints, 9629896 doc | `field_semantics_test` | UI Tester: DOM still showed autocomplete off and two inputs | ACCEPTED (documented in FRONTEND_ARCHITECTURE.md; the claim "autofill hints are set" is true in code, `autofillHints` on register/login/forgot/OTP, but not browser-verified) |
| FE-054 | 6c81f1f `liveRegion` on banners | no test asserts the live-region flag (code only: `bm_error_banner.dart:16`, `bm_text_field.dart:79`) | UI Tester: STILL BROKEN at DOM level before the fix | CUIB (test gap) |
| FE-055 | ac9071d | `a11y_controls_test` "FE-055: the logo is one image named Spenticals" | UI Tester VERIFIED | CLOSED |
| FE-056 | 6c81f1f | `login_lockout_test` "Enter in the password field submits the login (FE-056)" | UI Tester VERIFIED (UI-A8) | CLOSED |
| FE-057 | 6c81f1f | `login_lockout_test` "validators: phone" | UI Tester VERIFIED | CLOSED |
| FE-058 | none | n/a | Documented | DEFERRED (module 17: bundle Roboto) |
| FE-059 | none | n/a | Documented | ACCEPTED (desktop density; 48 dp on touch) |
| FE-060 | none | n/a | Documented | ACCEPTED (Edge focus quirk) |
| FE-061 | 190d00a | `a11y_controls_test` "FE-061: Back is visible and works when deep-linked", "Notifications and Sync status show Back when pushed" | none after the fix | CUIB |
| FE-062 | 9e8b1b8 (BmButton min 44x44) | `fe062_fe070_test` "Keep mine / Use server are >= 44 dp", "Save Category is >= 44 dp" | none | CUIB |
| FE-063 | 422f2d7 | `field_semantics_test` "otp form" (name "Verification code"); `bm_otp_input.dart:84` one-time-code hint | none (the axe "label" finding was browser-only) | CUIB |
| FE-064 | 6175989 + CORS 7e214de | `login_lockout_test` "FE-064: Retry-After 891 starts at 14:51, banner says 15 minutes"; `StoresContextTest` CORS block (asserts `Access-Control-Expose-Headers` contains Retry-After on the login and OTP 429) | Root cause was browser-only (header unreadable cross-origin); no browser re-check | CUIB |
| FE-065 | 15c5763 diagnostics + real-store tests | `theme_mode_test` group "SharedPreferencesThemeModeStore (FE-065)": "save writes the key and returns true for every mode", "a failing disk returns false instead of throwing" | Dev: NOT REPRODUCIBLE at this tip; the tester's repro was on 50b5c42; root cause never identified | OPEN (gate). A High bug with no independent retest. Close only when the UI Tester retests the real flow (Profile > Appearance > Light > reload; localStorage key `flutter.spenticals.themeMode`; no alert) |
| FE-066 | 28d7730 sheet surface built from the live theme | `theme_mode_test` "choosing Light applies instantly, persists, sheet stays open" (asserts mode, text, prefs; does NOT assert the sheet colour) | none; commit message says "UNVERIFIED: analyze/tests not run" for that commit | CUIB (test gap) |
| FE-067 | 6175989 | `login_lockout_test` (banner text "Too many failed login attempts.") | none | CUIB |
| FE-068 | 28d7730 | no test for drag handle or thumbnail/radio order | none | CUIB (test gap) |
| FE-069 | 1a72f77 | `phone_error_wrap_test` (390 px at 1.0/1.3/2.0 text scale) | none | CUIB |
| FE-070 | a52b1cb | `fe062_fe070_test` "Home scroll region is focusable and arrow keys scroll" | none | CUIB |
| FE-071 | 92433d9 | `login_flow_test` (asserts the exact copy; unknown user shows the same copy) | none | CUIB |
| FE-072 | 422f2d7, 9f1acc6 | `otp_forgot_pages_test`, `field_semantics_test`; nothing asserts the logo header, Back to login, timer icon | none | CUIB (test gap) |
| FE-073 | 422f2d7 | no test on arrow style or size (only Back tooltip tests) | none | CUIB (test gap) |
| FE-074 | a3627b0 | `edit_profile_dialog_test`, `profile_edit_validation_test` (behaviour only), `glyph_tone_test` "formatPhoneDisplay"; no test on filled fields or focus ring | none | CUIB |
| FE-075 | a3627b0 | no test on "Notifications" copy or the shield icon | none | CUIB (test gap) |

### 1d. Unnumbered items

| Item | Fix | Tests | Verification | Verdict |
|------|-----|-------|--------------|---------|
| UX-THEME-10 Budget plan | 8e277d9, f074fdc, 36d141a | `budget_plan_test` (75/80/90 default 80, unallocated card, over-allocated, empty, editor validation, add category, Review, Plans-tab nav, 1.3x/1.5x) | none (UI Tester: PENDING BUILD); numbers are mock | CUIB |
| UX-THEME-13 Categories | 2567039, 3af72e0 | `placeholders_test` "Categories" (filters, empty state, empty-save error, valid save lands on Custom); `fe062_fe070_test` Save Category 44 dp. No test for palette-key swatches, hover, Colour/Icon/Parent selects | none | CUIB (thin tests; list is in-memory only) |
| Glyph-tone rule | 7985f8b, 0ba0c04, ab560a0 | `glyph_tone_test` (3:1 on 18% tint, light; dark unchanged; usages) | none | CUIB (light-theme visual) |
| OTP resend countdown | 6c81f1f, b8c7e42, 9f1acc6 | `otp_resend_cooldown_test` (30 s, 429 Retry-After, fallback 30 s, cap 1 h, double tap) + backend cooldown suites | UI Tester: works against the real backend rules (30 s, label every 10 s) | CLOSED |
| Login lockout UI | 6c81f1f, 6175989, 9f78025 | `login_lockout_test` (countdown re-enables at zero, 891 s, missing header fallback, normal failure is not a lockout) | UI Tester: flow matched except countdown and banner (since fixed) | CUIB |
| Retry-After CORS exposure | 7e214de | `StoresContextTest` CORS block (login lock and OTP cooldown 429 carry `Access-Control-Expose-Headers: ...Retry-After`) | UI Tester diagnosed it in a browser; the fix was not re-run in one | CUIB (browser-only bug, backend test only) |

### 1e. Counts (71 items)

CLOSED 39 (backend/integration 14, OTP resend countdown 1, frontend 24). CUIB 23. ACCEPTED 7 (BE-025, BE-028, BE-030, FE-029, FE-053, FE-059, FE-060). DEFERRED 1 in scope (FE-058; FE-017, BE-031, INT-005, FE-027, FE-028 stay deferred per earlier sign-off). OPEN 1 (FE-065, a gate, not a known defect). FE-024 (light theme) follows the UX-THEME table below.

## 2. Cross-cutting checks

### 2a. Security (read from code)
- No secrets in tracked files. The default profile has no fallback secrets (`JWT_SECRET` and `CORS_ALLOWED_ORIGINS` are required; `SecretsValidator`). `application-local.yml` has dev-only defaults (DB `root`, local JWT secret); acceptable, local profile only.
- Backend `src/main` has no `log.*` calls, so no PII or token logging. `expose-dev-codes` defaults to false (`EXPOSE_DEV_CODES`), true only in the local profile.
- CORS: `SecurityConfig.java:72` exposes exactly `Authorization` and `Retry-After`. OK.
- Defaults: lockout 10 per username+IP, 50 per username, 100 per IP per 15 min; OTP cooldown 30 s (0..600). Store failures propagate as 503 (fail closed); `forgot-password` stays generic. Matches LOCAL_SETUP.md.
- Frontend: `RedactingLogInterceptor` is the only network logger, attached only when `config.enableNetworkLogs && !kReleaseMode`; `resolveNetworkLogs` is false for release and prod; an unknown `APP_ENV` fails closed to prod. `?mock=` is ignored in release.
- Finding (Low, ACCEPT for P0): `theme_mode_controller.dart` lines 28 and 52 call `debugPrint`, which still prints in release builds. It logs only a storage exception string (no PII or tokens), but contradicts "release builds never log". Keep it as the FE-065 diagnostic, then guard with `kDebugMode` after FE-065 closes (P0.5).
- No TODO/FIXME in `frontend/lib`.

### 2b. Design conformance (UX-THEME-N)
Basis: commits and code, dark goldens, and the UI Tester report up to 50b5c42. No post-fix independent comparison exists. Only dark goldens exist, so light-theme conformance rests on the UI Tester final pass.

| UX | Status | Documented deviations (accept for P0?) |
|----|--------|----------------------------------------|
| 1 tokens | MATCHED (pinned by contrast tests, both themes) | Roboto instead of the design sans (ACCEPT) |
| 2 toggle | FE-066/068 fixed; persistence FE-065 OPEN gate | none known |
| 3 onboarding | MATCHED (tester) | none |
| 4 auth | FE-064/067/069/071 fixed | none known |
| 5 OTP | FE-063/072/073 fixed | "OTP expires in 10 minutes" (backend TTL 10 min, design 5): ACCEPT. No "N attempts left" or "This code has expired" copy (backend returns neither): ACCEPT, P0.5 |
| 6 forgot | Three steps per 2475fd9 | none known |
| 7 Home | v1.1 per abeab7c | 4-tab nav vs the design's 5 (FE-042 decision): ACCEPT |
| 8 Transactions | abeab7c | none known; mock data |
| 9 Add expense | 2753db5, 764e7f6 | submit is a local sink; receipt is a coming-soon placeholder: ACCEPT |
| 10 Budget plan | 8e277d9, f074fdc, 36d141a | Plans-tab nav with no top-left Back (CTO_DECISION_BUDGET_PLAN_NAV, Option A); mock numbers; Save Plan is coming soon: ACCEPT |
| 11 Profile | FE-075, 1864432 | Sync status inside Preferences (FE-042 note): ACCEPT |
| 12 Edit profile | FE-074 | none known |
| 13 Categories | 2567039, 3af72e0 | in-memory add only; no Cancel button per design: ACCEPT |

### 2c. Leftover dev-only artifacts
- `frontend/tool/appearance_probe.dart`: dev-only FE-065 probe ("NOT FOR RELEASE"). Remove before tag; the FE-065 evidence lives in the tests. `bootstrapWith` can stay as the real `main` seam.
- `frontend/tool/screenshots_test.dart`: needs `SCREENSHOT_DIR` and has no "not for release" header. Remove it, or add a header and a line in README_FRONTEND_SETUP.md. Commit 5024b02 already removed two other probes.
- No logs, patches, stray pngs or golden-failure artifacts are tracked (e49ed9d cleaned them). The macOS registrant change (`shared_preferences_foundation`) is legitimate and matches `pubspec.yaml`.
- The main checkout working tree is dirty and must not be committed: `backend/.classpath`, `backend/.settings/*`, `backend/.vscode/settings.json`, and untracked root `package.json`, `package-lock.json`, `wt-v3-chrome/`.

### 2d. Tracker and doc accuracy (exact edits)
- `frontend/FRONTEND_ARCHITECTURE.md` line 129: replace the bullet with: "**FE-065 (NOT REPRODUCIBLE at the current tip, pending UI Tester re-check on the real login flow).** The UI Tester reported that the Appearance choice was not saved on a web release build (50b5c42). The developer could not reproduce it on the merged tip; storage failures are logged (debugPrint) and covered by tests against the real shared_preferences store. This is not an accepted limitation; it closes on the UI Tester's retest." Line 69: replace "(persistence on web release builds is unverified, see FE-065)" with "(persistence is covered by tests; web release re-check pending, see FE-065)".
- `BUG_TRACKER.md` on v_0.0.1 is stale: BE-023/024/026/029 "In progress" become "Fixed (merged)"; BE-040..046 "(merge pending)" become "Fixed (merged), re-verified by Auth Tester"; BE-029 drops "OWNER DECISION PENDING" once confirmed; FE-013..016, 018..023, 025, 026 get statuses per 1b; add rows FE-040..075 (from `test/ui`, with the final statuses above), INT-010/011 and BE-070 (absent on v_0.0.1); INT-003 becomes Resolved.
- `backend/LOCAL_SETUP.md` is accurate for lockout, cooldown, BE-024/025/027/028/030/045 and the phone rules. Missing: one sentence that CORS exposes `Authorization` and `Retry-After` (browsers need Retry-After for the countdowns).

## 3. Remaining gates before tag `p0-closure-complete`
1. Full backend suite on merged v_0.0.1 green, with real Redis and PostgreSQL: `SPENTICALS_TEST_REQUIRE_REDIS=true` and `SPENTICALS_TEST_REQUIRE_PG=true`, so BE-023/024 tests cannot skip silently.
2. Full Flutter suite and `flutter analyze` on merged v_0.0.1 (running now); goldens unchanged after the run.
3. Merge `test/ui` into v_0.0.1 (specs, tracker rows, report), then the UI Tester final pass on the release web build against the real backend: FE-065 retest (Profile > Appearance > Light > reload, localStorage key, no alert); FE-066/068 (sheet in both themes); FE-061/062/063/064/067/069..075; FE-054 (aria-live) and FE-053 (autocomplete) at DOM level; FE-018 sweep (UI-N12); UX-THEME-9/10/13; glyph tone in light; login lockout countdown (header equals button); OTP resend countdown; axe on all pages. Any new High or Medium blocks the tag.
4. Remove or label `frontend/tool/appearance_probe.dart` and `screenshots_test.dart`.
5. Apply the tracker and doc edits in 2d (FE-065 wording, tracker rows, LOCAL_SETUP CORS line).
6. Owner confirms the BE-029 default (30 s).

Follow-ups (P0.5/P1, not blockers): tests for the FE-054 live region, FE-066 sheet colour, FE-068, FE-072/073/075 and Categories swatches/hover; light-theme goldens; guard the theme `debugPrint` with `kDebugMode` after FE-065 closes; OTP "attempts left" and expired copy (needs backend support); bundle Roboto (FE-058, module 17); real persistence for Add expense, Budget plan and Categories (BE-031, modules 5+); general rate limiter and CI with `SPENTICALS_TEST_REQUIRE_PG` (module 17, INT-005); `server.forward-headers-strategy` deployment checklist; UX-THEME-14 Plans overview.

## 4. Overall verdict
READY TO TAG once gates 1 to 6 pass. No known defect blocks the tag, but FE-065 (High) stays OPEN until the UI Tester retest, and 23 items are CUIB because no frontend fix after 50b5c42 has had independent browser verification. If the final UI Tester pass is skipped, the tag should not be cut.
