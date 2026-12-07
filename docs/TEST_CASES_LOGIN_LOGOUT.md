# Login and logout test-case catalogue

Scope: every way a user signs in (password by e-mail or phone, OTP) and signs out, on the backend API, in the Flutter app
(widget/controller level) and in a real browser (Playwright). Written against branch `feature/p0-hardening`
(commit `c0e641d`).

How to read the tables

* **ID**: `LI` = login, `LO` = logout, `SE` = session, `CO` = console hygiene, `CC` = concurrency.
  Layer suffix: `UNIT`, `API` (integration over HTTP, real security chain, real Postgres, memory session stores),
  `CTL` (Flutter controller/interceptor), `APP` (Flutter widget over the real router), `E2E` (browser).
* **Automated test**: the test ID is in the test's display name / description, so `grep "LI-API-07"` finds it.
  `MANUAL` = not automated (reason given). `DISABLED (BUG-n)` = the test exists and is disabled with the bug text;
  enable it when the bug is fixed.
* Preconditions are listed once per section when common to all rows.

Where the automated tests live

| Layer | Files |
|---|---|
| Unit | `backend/src/test/java/com/spenticals/auth/LoginLogoutDtoValidationTest.java` |
| API / integration | `.../auth/e2e/LoginE2ETest.java`, `LogoutE2ETest.java`, shared harness `AuthApiHarness.java` |
| Concurrency | `.../auth/e2e/LoginLogoutConcurrencyE2ETest.java` |
| Flutter controller / interceptor | `frontend/test/features/auth/login_logout_controller_test.dart` |
| Flutter widget (real `SpenticalsApp`, router, guards) | `frontend/test/features/auth/login_flow_test.dart`, `logout_flow_test.dart` (fake backend: `frontend/test/support/scripted_auth.dart`) |
| Browser e2e | `frontend/e2e/specs/*.spec.js` (run steps: `frontend/e2e/README.md`) |

Existing related tests (not duplicated): `StoresContextTest` (Redis-down matrix, token 401 JSON, CORS), `OtpConcurrencyTest`,
`AuthServiceImplSecurityTest`, `RefreshTokenStoreContractTest`, Flutter `session_test`, `session_integration_test`,
`offline_session_test`, `reset_to_login_test`, `field_semantics_test`.

Known product behaviour the tests encode

* Login failure is always `401 {"message":"Invalid username or password"}` (wrong password, unknown user, inactive or banned user).
* Access tokens are stateless JWTs (default TTL 15 min): logout and password reset revoke **refresh** tokens only, an
  already issued access token stays valid until it expires (LO-API-08).
* `POST /auth/logout` is public and idempotent: always `200` for any non-blank token, `503` only when the session store is down.
* Refresh tokens rotate on every refresh; each login creates an independent session.
* OTP verification for an address without an account succeeds but issues no tokens.
* Changing the password while logged in does not exist yet (the "Change Password" tile is a UI mock): only the
  forgot/reset flow can change a password, and it revokes all sessions.

## Bugs found by these tests (production code was NOT changed by the tester)

Status after the Senior Dev's backend queue (`feature/p0-close-backend`, re-verified by the tests in this catalogue):

| Bug | Sev | What the test proved | Verdict |
|---|---|---|---|
| BE-040 | High | refresh of a BANNED/INACTIVE user is 401 and ends all that user's sessions | VERIFIED FIXED (LI-API-26) |
| BE-041 | High | otp/verify issues no tokens for a non-ACTIVE account | VERIFIED FIXED (LI-API-22) |
| BE-042 | Medium | login lockout: 10 failures per identifier+IP / 15 min, then 429 + Retry-After, correct password refused during the lock, atomic under concurrency, identical for unknown/inactive, works on real Redis | VERIFIED FIXED (LK-API-01..15) |
| BE-043 | Medium | passwords are limited to 72 UTF-8 bytes: 400 at register/reset, generic 401 at login, no silent BCrypt truncation | VERIFIED FIXED (PW-API-01..05, LI-API-10b/10c) |
| BE-044 | Low | NUL/control characters in username -> generic 401, in other fields -> 400, never 500 | VERIFIED FIXED (LI-API-11b, NM-API-06) |
| BE-045 | Info | /users/me is 401 for a banned/inactive account's still-valid token | VERIFIED FIXED (LI-API-27) |
| BE-046 | Low | the phone DTO `@Size(max=20)` ran on the raw text, so a valid number with many separators was 400 | VERIFIED FIXED (PH-API-13/14, commit 1d081f4) |

Behaviour changes caused by the fixes that the tests now encode (not bugs):
* While the session store is down, every well-formed login answers 503 (the lockout counters are read before the password), not only the ones with the right password (LI-API-16).
* TAB / newline anywhere in a login username is a control character: generic 401, no trimming (LI-API-03).
* Names: leading/trailing invisible characters (e.g. a trailing BEL) are stripped, only interior control characters are rejected (NM-API-04).

---

## 1. Login: backend (layer API unless noted)

Preconditions: backend running with memory stores (or Redis), a registered ACTIVE user `U` (password `Password123!`).

| ID | Title | Steps | Expected | Automated test |
|---|---|---|---|---|
| LI-API-01 | Login by e-mail, response shape | `POST /auth/login {username:U.email,password}` | 200, `success:true`, message "Login successful", `data` = exactly `accessToken` (3-part JWT), `refreshToken`, `tokenType:"Bearer"`, `accessTokenExpiresAt` (~15 min ahead, equals JWT `exp`); no password hash; JWT `sub`=e-mail; the access token returns the same user on `GET /users/me` | LoginE2ETest |
| LI-API-02 | Login by phone | Register with phone; login with phone, with inner spaces, with outer spaces | 200 each, same account | LoginE2ETest |
| LI-API-03 | E-mail case-insensitive + trimmed | login with UPPER-CASE, surrounding spaces; TAB/newline variants | 200; TAB/newline (control characters) 401 | LoginE2ETest |
| LI-API-04 | Password exact | wrong case, trailing/leading space | 401 | LoginE2ETest |
| LI-API-05 | Wrong password | login with wrong password | 401, message "Invalid username or password", `data:null`, no tokens | LoginE2ETest |
| LI-API-06 | Unknown user = wrong password | login with unknown e-mail / unknown phone | identical status AND body to LI-API-05 (no enumeration) | LoginE2ETest |
| LI-API-07 | Inactive / banned | set status INACTIVE then BANNED, login with the right password | identical 401 body, status name never leaked; reactivation restores login | LoginE2ETest |
| LI-API-08 | Blank / missing / null fields | `{}`, missing either, "", "   ", nulls | 400, `success:false`, no tokens | LoginE2ETest |
| LI-API-09 | Malformed requests | broken JSON, plain text, `[]`, `"str"`, empty body; form content type; GET | 400 (no stack trace/jackson text); 415; 401/403/405 | LoginE2ETest |
| LI-API-10 | Very long input | 200 000-char username and/or password | 400/401/413, never 500, fast, server stays healthy | LoginE2ETest |
| LI-API-10b | Longest valid password (72 chars) | register + login with 72 chars; 71 chars | 200 / 401 | LoginE2ETest |
| LI-API-10c | 73-100 char password at register | register with 100 chars | 201 or 400, never 500 (now 400) | LoginE2ETest (BE-043 fixed) |
| LI-API-11 | Injection-looking strings | SQL (`' OR '1'='1`, `x'; DROP TABLE users;--`), JNDI, HTML, JSON-escape tricks in username/password; NoSQL objects/arrays as values; extra property `role:ADMIN` | 401 generic (or 400 for non-string types), never 200 for bad credentials, never 500; extra property ignored; DB intact, legit login still works | LoginE2ETest |
| LI-API-11b | Control characters in username | NUL, SOH, DEL inside the username; a username that is only NUL | 401 generic; 400 for the NUL-only blank | LoginE2ETest (BE-044 fixed) |
| LI-API-12 | Refresh token per login, independent sessions | register, login twice | 3 distinct refresh tokens; each refreshable; a rotated token is single-use (replay 401); refreshing one does not affect the others | LoginE2ETest |
| LI-API-13 | Stale/garbage `Authorization` header on login | send `Bearer garbage` / 5000 chars | login still 200 (public endpoint) | LoginE2ETest |
| LI-API-14 | Password never echoed | wrong login, blank-username with password, truncated JSON | response bodies do not contain the password | LoginE2ETest |
| LI-API-15 | Brute force throttling | see section 8 (LK-API-xx) | 429 + Retry-After after 10 failures | LoginLockoutE2ETest, LoginLockoutRedisE2ETest, ThrottleAndCooldownConfigE2ETest (BE-042 fixed) |
| LI-API-16 | Redis outage | app with dead Redis: valid credentials; wrong password; unknown user; `{}` | 503 generic for all well-formed logins (identical bodies, no host/exception text; the lockout store is read first); 400 for `{}`; healthy instance logs in fine | LoginE2ETest |
| LI-API-17 | OTP login success | `otp/send` (dev code) then `otp/verify` (destination upper-case + spaces) | 200, `verified:true`, `verificationToken`, `tokens` usable on `/users/me` and refreshable | LoginE2ETest |
| LI-API-18 | OTP wrong / never sent | wrong code; verify without send; too-short/blank otp; blank destination | 400 "OTP is invalid or expired" (identical for wrong and never-sent), 400 validation; right code still works after one miss | LoginE2ETest |
| LI-API-19 | OTP lockout | N (=3 in test) wrong attempts, then the right code | 400 for all, even the right code; a fresh `otp/send` starts a new counter and works | LoginE2ETest (+ OtpConcurrencyTest, StoresContextTest) |
| LI-API-20 | OTP single-use / resend | verify twice; send twice and use the first code | replay 400; superseded code 400 | LoginE2ETest |
| LI-API-21 | OTP for address without account | send+verify for a stranger address | 200 `verified:true` but `tokens:null` | LoginE2ETest |
| LI-API-22 | OTP for banned/inactive user | status BANNED, send+verify | 200 but `tokens:null` (or 400) | LoginE2ETest (BE-041 fixed) |
| LI-API-23 | Reset then login | forgot -> reset with new password | new password 200, old 401, ALL earlier sessions' refresh tokens 401, reset token single-use | LoginE2ETest |
| LI-API-24 | Reset validation | new password too short/blank/101 chars | 400 each; old password still works; token not consumed by invalid attempts | LoginE2ETest |
| LI-API-25 | Forgot is generic | forgot for known vs unknown; reset with garbage token | both 200 (unknown: no token); garbage 400 | LoginE2ETest |
| LI-API-26 | Banned user's refresh | two sessions, ban, refresh | 401 "Refresh token is invalid or expired"; the other session is revoked too, even after reactivation | LoginE2ETest (BE-040 fixed) |
| LI-API-27 | Banned/inactive user's live access token | register, ban (then INACTIVE), `GET /users/me` with the old token | 401 "Authentication required"; reactivated: 200 again | LoginE2ETest (BE-045 fixed) |
| LI-API-28 | Token TTL | UNIT/config | access TTL default 15 min, refresh 30 days (config) | covered by LI-API-01 (exp window) + ConfigResolutionTest |
| LI-UNIT-01 | `LoginRequest` validation | blank/null username/password | violation on the right property | LoginLogoutDtoValidationTest |
| LI-UNIT-02 | `LoginRequest` accepts any non-blank content | phone-like, SQL-like | no violations | LoginLogoutDtoValidationTest |
| CC-API-01 | Concurrent logins of one user | 20 parallel logins | all 200, 20 distinct, usable refresh tokens | LoginLogoutConcurrencyE2ETest |
| CC-API-06 | Mixed parallel traffic | good/bad logins, garbage logout/refresh | only 200/400/401, no 5xx | LoginLogoutConcurrencyE2ETest |

## 2. Logout: backend

Preconditions: registered user, one or more logins.

| ID | Title | Steps | Expected | Automated test |
|---|---|---|---|---|
| LO-API-01 | Logout revokes that session | login, `POST /auth/logout {refreshToken}`, then refresh | 200 "Logout successful", `data:null`, token not echoed; refresh then 401 "Refresh token is invalid or expired" | LogoutE2ETest |
| LO-API-02 | Other sessions survive | 3 sessions, logout one | the other two refresh with 200 | LogoutE2ETest |
| LO-API-03 | Double logout idempotent | logout same token 3 times | 200 each, identical body | LogoutE2ETest |
| LO-API-04 | Unknown / garbage / huge token | random strings, UUID, SQL text, 100k chars | 200, body identical to a real logout; revokes nothing of other sessions | LogoutE2ETest |
| LO-API-04b | Control characters in token | NUL, newline, tab | 200 or 400, never 5xx | LogoutE2ETest |
| LO-API-05 | Missing / blank / null token, malformed JSON | `{}`, "", "   ", null, broken JSON, `[]`, empty; wrong content type; GET | 400 (no stack trace); 415; 401/403/405 | LogoutE2ETest |
| LO-API-06 | Already expired refresh token | token created with a past expiry, logout, refresh | 200; refresh 401 | LogoutE2ETest |
| LO-API-07 | Logout with expired / garbage access token | `Authorization: Bearer <expired JWT>` or `garbage` | 200 and session revoked (logout is public) | LogoutE2ETest |
| LO-API-08 | Access token outlives logout (documented) | logout, then `/users/me` with the old access token | 200 until expiry (accepted limitation); refresh 401; exposure window <= 15 min | LogoutE2ETest |
| LO-API-09 | Token trimmed, never echoed | logout with surrounding whitespace | 200, revoked, token not in body | LogoutE2ETest |
| LO-API-10 | Old rotated token | refresh (rotate), then logout with the old token | 200 no-op; the current token still works | LogoutE2ETest |
| LO-API-11 | Logout then login as another user | A logs out, B logs in | `/users/me` returns B; A's refresh 401 | LogoutE2ETest |
| LO-API-12 | Possession of the refresh token is the proof | B's access token + A's refresh token | A's session revoked, B's untouched | LogoutE2ETest |
| LO-API-13 | Password reset = logout everywhere | reset password | all earlier refresh tokens 401 | LogoutE2ETest (+ LI-API-23) |
| LO-API-14 | Redis outage | logout and refresh on app with dead Redis | 503 generic; `{}` still 400 | LogoutE2ETest |
| LO-API-15 | Re-login after logout | logout, login | new distinct session; old token 401 | LogoutE2ETest |
| LO-UNIT-01 | `LogoutRequest` validation | null/blank token | violation on `refreshToken` | LoginLogoutDtoValidationTest |
| CC-API-02 | Concurrent refresh of one token | 8 parallel refresh, 10 rounds | exactly one 200, seven 401 | LoginLogoutConcurrencyE2ETest |
| CC-API-03 | Logout racing refresh | refresh x2 and logout x2 in parallel, 25 rounds | logouts always 200; at most one refresh wins; original token dead afterwards | LoginLogoutConcurrencyE2ETest |
| CC-API-04 | Parallel double logout | 10 parallel logouts | all 200 | LoginLogoutConcurrencyE2ETest |
| CC-API-05 | Parallel logout of one session | 6 parallel logouts | other session unaffected | LoginLogoutConcurrencyE2ETest |

## 3. App: login (Flutter widget/controller layer)

Preconditions: app started on the real router with a fake in-memory backend (`ScriptedAuth`); onboarding seen unless stated.

| ID | Title | Expected | Automated test |
|---|---|---|---|
| LI-APP-01 | Login form content | "Welcome back", "Email or phone", "Password", Log In, Forgot Password, Use OTP, Register link | login_flow_test |
| LI-APP-02 | Form validation messages | blank submit shows the server message inline (`username must not be blank`, then `password must not be blank`); typing clears the error; stays on login | login_flow_test |
| LI-APP-03 | Register-mode validation | password < 8 chars: "Password must be between 8 and 100 characters.", no request | login_flow_test |
| LI-APP-04 | Show/hide password | obscured by default, tooltip toggles Show/Hide password, obscure flag flips | login_flow_test |
| LI-APP-05 | Loading / disabled state | while the request is pending: "Please wait...", button disabled, mode link disabled, a second tap sends nothing; completes to Home | login_flow_test |
| LI-APP-06 | Wrong password | inline "Invalid username or password", fields kept, nothing stored, button enabled; retry succeeds and error disappears | login_flow_test |
| LI-APP-07 | Unknown user | same message as LI-APP-06 | login_flow_test |
| LI-APP-08 | Success by e-mail | Home shown; access, refresh, user id persisted | login_flow_test |
| LI-APP-09 | Phone / messy e-mail | username sent verbatim, accepted | login_flow_test |
| LI-APP-10 | Password sent as typed, masked | no trimming, field obscured | login_flow_test |
| LI-APP-11 | Backend unreachable on submit | "Could not connect to the server. Check your internet connection.", no raw exception text, retry works | login_flow_test |
| LI-APP-12 | Failure does not break other pages | session state `AsyncData(null)` (no error/loading); Forgot Password and OTP pages still open | login_flow_test |
| LI-APP-13 | Protected route redirects | home/profile/transactions/budget-plan/groups/reports -> register/login page | login_flow_test |
| LI-APP-14 | Login screen not shown to a signed-in user | /register, login mode, /otp, /forgot-password, / -> Home | login_flow_test |
| LI-APP-15 | Session restore after reload | rebuilt app on the same storage -> Home, exactly one `/users/me`, no second login | login_flow_test |
| LI-APP-16 | Navigation links | Forgot Password and back arrow; Use OTP | login_flow_test |
| LI-APP-17 | Mode switch resets error | error gone after switching to Register | login_flow_test |
| LI-APP-18 | No secrets in the console | `debugPrint` output has no password/token | login_flow_test |
| LI-APP-19 | OTP login success | dev OTP shown, verify -> Home, tokens stored | login_flow_test |
| LI-APP-20 | Wrong/expired OTP | snackbar "OTP is invalid or expired", stays on OTP page, nothing stored | login_flow_test |
| LI-APP-21 | OTP without account | snackbar "Account login is not available...", not signed in | login_flow_test |
| LI-APP-22 | OTP buttons re-enabled after a request | Verify OTP enabled again | login_flow_test |
| LI-CTL-01 | Controller login success | tokens + expiry + user id stored, state holds profile | login_logout_controller_test |
| LI-CTL-02 | Bad credentials | throws, state unchanged, storage untouched | login_logout_controller_test |
| LI-CTL-03 | `/users/me` fails right after login | tokens rolled back, error rethrown | login_logout_controller_test |
| LI-CTL-04 / 05 | OTP login at controller level | tokens -> true; no tokens -> false; wrong OTP throws | login_logout_controller_test |
| LI-CTL-06 | Second login replaces first user | new tokens/user id | login_logout_controller_test |
| LI-CTL-07 | Login clears "session kept offline" | flag false | login_logout_controller_test |
| LI-CTL-08 | Auth endpoints bypass | login/logout carry no `Authorization`, a 401 there never triggers refresh | login_logout_controller_test |
| LI-CTL-09 | Expired access token auto-refresh | 3 parallel requests -> exactly one refresh, all succeed, tokens rotated | login_logout_controller_test (+ session_integration_test) |
| SE-APP-xx | Offline-at-startup banner/Retry, session kept | banner "Can't reach the server", Retry stays/succeeds | existing offline_session_test |
| LI-MAN-01 | Real device keyboard/autofill, biometric tile, long-press password reveal | not automatable in widget tests | MANUAL |
| LI-MAN-02 | Visual layout of the login form at 320-600 px, dark theme | screenshots reviewed by a human | MANUAL |

## 4. App: logout (Flutter widget/controller layer)

| ID | Title | Expected | Automated test |
|---|---|---|---|
| LO-APP-01 | Sign Out | API called with the stored refresh token; server session revoked; secure storage contains only `onboarding_seen` | logout_flow_test |
| LO-APP-02 | Session state | `AsyncData(null)`, no error, not loading | logout_flow_test |
| LO-APP-03 | Navigation | register/login page shown, not Home/Profile | logout_flow_test |
| LO-APP-04 | Back/history/deep links | every protected route redirects; popping does not reveal a protected page | logout_flow_test |
| LO-APP-05 | Reload after logout | stays signed out, no restore call | logout_flow_test |
| LO-APP-06 | Backend down at logout | logout attempted, local state still cleared, no scary error | logout_flow_test |
| LO-APP-07 | API 503 at logout | same | logout_flow_test |
| LO-APP-08 | Different user after logout | new user's profile shown, old name/e-mail absent, user id replaced | logout_flow_test |
| LO-APP-09 | Double logout | no server call without a token, stays signed out | logout_flow_test |
| LO-APP-10 | Identifying data removed | access, refresh, expiry, user id all deleted | logout_flow_test |
| LO-APP-11 | Other device unaffected | the other session's refresh token still valid on the server | logout_flow_test |
| LO-APP-12 | Server-side expiry | signed out, routed to login, no logout call | logout_flow_test |
| LO-APP-13 | Repeated sign-in/out cycles | exactly one live server session | logout_flow_test |
| LO-CTL-01..07 | Controller semantics | one call with the stored token; no token/empty token -> no call; offline/401/500/503/exception swallowed and local session ends; concurrent logouts safe; restore after logout finds nothing; `handleSessionExpired` makes no server call | login_logout_controller_test |
| LO-CTL-08 | Revoked refresh token elsewhere | refresh 401 clears tokens and reports session expired | login_logout_controller_test |
| LO-MAN-01 | Password change revokes all sessions | feature does not exist yet (mock tile); only reset does (LI-API-23) | MANUAL / not implemented |

## 5. Browser e2e (Playwright, real backend + Flutter web build)

Preconditions: see `frontend/e2e/README.md`. Each test uses a unique account.

| ID | Title | Expected |
|---|---|---|
| LI-E2E-01 | Login by e-mail, reload | Home, session in storage, reload keeps session |
| LI-E2E-02 | Login by phone, then messy e-mail | both reach Home |
| LI-E2E-03 | Wrong password | generic inline error, stays on login, no session storage, retry works |
| LI-E2E-04 | Unknown user | same message, no "not found/inactive/banned" wording |
| LI-E2E-05 | Empty submit | server validation message inline |
| LI-E2E-06 | Register password validation | client-side message |
| LI-E2E-07 | Protected routes signed out | redirect to `#/register` |
| LI-E2E-08 | Signed-in user | register/login/otp/forgot -> Home |
| LI-E2E-09 | Show/hide password | accessible name toggles |
| LI-E2E-10 / 11 | OTP login / wrong OTP | Home / generic error |
| LI-E2E-12 | Password reset then login | new password works, old rejected |
| LO-E2E-01 | Sign Out | one `/auth/logout` call, storage cleared (only onboarding flag), redirect to register |
| LO-E2E-02 | Server-side revocation | the logged-out refresh token is 401 on the server, other session 200 |
| LO-E2E-03 | Back / deep links / reload after logout | never a protected page, stays signed out |
| LO-E2E-04 | Different user after logout | new account's e-mail shown, old one absent |
| LO-E2E-05 | Backend unreachable during logout | local state cleared, redirected |
| LO-E2E-06 | API 503 during logout | local state cleared |
| SE-E2E-01 | Session restore | reload and new tab restore the session |
| SE-E2E-02 | Corrupted access token | silent recovery (refresh) or clean login, no crash |
| SE-E2E-03 | Offline at startup | banner "Can't reach the server", login form, session kept, Retry offline stays, Retry online -> Home |
| SE-E2E-04 | Rejected session | refresh 401 -> signed out, tokens cleared |
| SE-E2E-05 | Expired access token auto-refresh (SLOW, opt-in `E2E_SLOW=1`, backend TTL 1 min) | reload -> 401 on `/users/me`, refresh 200, Home |
| SE-E2E-06 | Expired token + revoked session (SLOW) | reload ends signed out, tokens cleared |
| CO-E2E-01 | No secrets in console | no password, e-mail, phone, JWT or page error during register/login/logout |

## 6. Cases that remain manual / not automatable here

| ID | Why |
|---|---|
| LI-MAN-01, LI-MAN-02 | device keyboard/autofill and visual review |
| LO-MAN-01 | change-password feature not implemented (UI tile is a mock) |
| OTP real expiry (10 min) | the TTL is a constant; expiry itself is covered at store level (`VerificationCodeStoreContractTest`), the API test covers "never sent / consumed / superseded" which share the same response |
| Real Redis outage (not a closed port) | covered with a closed port; a real mid-session Redis kill is an ops drill |
| Brute-force throttling | blocked by BE-042 (test disabled until implemented) |

## 7. OTP resend cooldown (BE-029)

Preconditions: memory stores (`OtpResendCooldownE2ETest`, 3 s cooldown so the "allowed again" case is quick) and the same cases on a real Redis 7.4 (`OtpResendCooldownRedisE2ETest`); production default and validation in `ThrottleAndCooldownConfigE2ETest`.

| ID | Title | Expected |
|---|---|---|
| OT-API-01 | First send for a destination | 200 |
| OT-API-02 | Second send inside the cooldown | 429, `Retry-After` 1..cooldown, failure body, no code in the body; stays blocked when hammered |
| OT-API-03 | Pending OTP after a blocked resend | the first code still verifies (200) |
| OT-API-04 | After the cooldown | send allowed (polled, no fixed sleep); the new code replaces the old one |
| OT-API-05 | Per destination | other destinations unaffected |
| OT-API-06 | Normalisation | upper-case e-mail, surrounding spaces, phone with spaces share the cooldown |
| OT-API-07 | Enumeration-safe | registered and unregistered destinations get the same status, message shape and headers |
| OT-API-08 | Forgot-password | never 429; does not start a cooldown for otp/send |
| OT-API-09 | Cooldown 0 | disables the limit (ThrottleAndCooldownConfigE2ETest) |
| OT-API-10 | Concurrency | 10 parallel sends: exactly one 200, nine 429; the 200's code verifies |
| OT-API-11 | Wrong-guess counter | 2 wrong guesses + blocked resend + right code = still valid (counter untouched) |
| OT-API-12 | Redis outage | 503 generic (ThrottleAndCooldownConfigE2ETest) |
| OT-API-13 | Real Redis | the whole class runs on real Redis (OtpResendCooldownRedisE2ETest) |
| OT-API-14 | Validation | blank / control-character destination is 400 and does not consume the cooldown |
| OT-API-15 | Default | 30 s (Retry-After 25..30) (ThrottleAndCooldownConfigE2ETest) |
| OT-API-16 | Config validation | 601, -1, 99999 stop the app from starting; 0, 1, 600 accepted (ThrottleAndCooldownConfigE2ETest) |

## 8. Failed-login lockout (BE-042)

`LoginLockoutE2ETest` (memory) and `LoginLockoutRedisE2ETest` (real Redis) use the production defaults except the per-IP counter; the configuration cases are in `ThrottleAndCooldownConfigE2ETest`.

| ID | Title | Expected |
|---|---|---|
| LK-API-01 | Ten wrong passwords, then the eleventh | 401 x10, then 429 + `Retry-After` (1..900) + "Too many failed login attempts. Try again in N minute(s)." |
| LK-API-02 | Correct password during the lock | 429, no tokens |
| LK-API-03 | Success resets the identifier+IP counter | 9 failures, success, 10 more failures all 401 |
| LK-API-04 | Enumeration-safe | unknown, inactive (even with the right password) and wrong-password accounts lock at the same attempt with the same message |
| LK-API-05 | Per account | another user from the same IP still logs in |
| LK-API-06 | Normalised identifier | case, spaces share one counter |
| LK-API-07 | Login only | refresh, logout, /users/me keep working while locked |
| LK-API-08 | Concurrency | 30 parallel wrong logins: exactly 10 evaluated (401), 20 locked (429) |
| LK-API-09 | Concurrency with the correct password in the burst | only 200/401/429; at most 10 evaluations when no success happened |
| LK-API-10 | Edge inputs | >72-byte passwords count like any wrong password |
| LK-API-11 | Validation errors | 400 for malformed bodies, not counted |
| LK-API-12 | `login-throttle.enabled=false` | no 429 |
| LK-API-13 | Window | with a 1-minute window the lock ends (polled up to 80 s) and the correct password works |
| LK-API-14 | Per-identifier backstop | limit 5 across IPs |
| LK-API-15 | Per-IP backstop | limit 5: spraying usernames locks the IP; OTP send unaffected |

## 9. Passwords (72 bytes), names, control characters (BE-043, BE-026, BE-044) - `PasswordAndNameE2ETest`

| ID | Title | Expected |
|---|---|---|
| PW-API-01 | ASCII boundary | 72 bytes works (register+login), 73 -> 400 and no account created |
| PW-API-02 | Multibyte boundaries | 2-, 3-, 4-byte characters: exactly 72 bytes works, more is 400; 71 ASCII + 1 two-byte char (72 characters, 73 bytes) is 400 |
| PW-API-03 | Minimum 8 characters | 7 -> 400, 8 -> 201, 8 two-byte characters fine |
| PW-API-04 | Login with > 72 bytes | generic 401 identical to a wrong password; no silent truncation (real password + tail is 401) |
| PW-API-05 | Reset | 73 bytes -> 400 without consuming the token; 72 bytes works; sessions revoked |
| NM-API-01 | Accepted names | trimmed, NFC-normalised, Devanagari, CJK, emoji-only, punctuation |
| NM-API-02 | Blank-looking names | empty, spaces, NBSP, em space, ideographic space, ZWSP, BOM, U+2028 -> 400 "fullName ..." |
| NM-API-03 | Length | 100 code points ok (also 100 emoji = 200 UTF-16 units), 101 -> 400, measured after normalisation and stripping |
| NM-API-04 | Interior control characters | 400, never 500 |
| NM-API-05 | PUT /users/me | same rules and normalisation |
| NM-API-06 | Control characters elsewhere | e-mail, phone, OTP/forgot destination, locale -> 400 |

## 10. Phone numbers (INT-010 / INT-011) and login timing (BE-070) - `PhoneE2ETest`, `PhoneSpellingThrottleE2ETest`

| ID | Title | Expected |
|---|---|---|
| PH-API-01 | One number, many spellings | first registers (stored as +91XXXXXXXXXX), every other spelling is 409 "A user with this phone number already exists" |
| PH-API-02 | Boundaries | +7 digits 400, +8/9/12/15 digits 201, +16/+20 400; bare 10-digit starting 6-9 ok, starting 0-5, 9 or 11 digits 400 |
| PH-API-03 | Invalid characters | Arabic-Indic/full-width digits, letters, stray or double +, "+" alone, trailing +, slashes, tabs -> 400; no phone or blank phone is fine |
| PH-API-04 | Login by spelling | five spellings of one number all log in; wrong password 401; another number 401 |
| PH-API-05 | Legacy rows (written by SQL) | exact typed string (and with spaces) logs in; the +91 spelling does not find a legacy row (401); non-phone legacy values still match exactly |
| PH-API-06 | Concurrent duplicates | 10 parallel registers with one number (mixed spellings): one 201, nine 409; 10 parallel with one e-mail: one 201, nine 409; no 5xx |
| PH-API-07 | PUT /users/me | other user's number 409; own number in another spelling 200 (canonical stored); invalid 400; change frees the old number; blank clears |
| PH-API-08 | OTP/forgot/reset by spelling | all reach the same account; reset revokes sessions |
| PH-API-09 | Rejected register creates nothing | invalid phone -> 400 and the e-mail stays free |
| PH-API-10 | BE-070 timing parity (FYI numbers printed) | unknown e-mail, known user wrong password, inactive user, unknown phone: medians within 0.6-1.6x of each other |
| PH-API-11 | Shared lockout | 10 attempts spread over 4 spellings, then 429 for any spelling |
| PH-API-12 | Shared cooldown and code | OTP sent to one spelling blocks the others (429) and verifies through another |
| PH-API-13 | Long spellings (BE-046) | validity decided after normalisation: `  +91 (853) 997-5240 ` -> 201 (stored +91...), other spellings 409; raw cap 64 (64 ok, 65 -> 400); +20 digits 400, +15 digits ok; PUT /users/me with separators 200 |
| PH-API-14 | Destination raw cap (BE-046) | OTP send/verify and forgot destinations: 254 characters pass, 255 -> 400; the login username is not capped |

## 11. Real Redis (BE-024, BE-023) - `AuthRealRedisE2ETest`, `*RedisE2ETest`

Run with `SPENTICALS_TEST_REDIS_URL` (e.g. a throw-away `redis:7.4-alpine`); skipped without it unless `SPENTICALS_TEST_REQUIRE_REDIS=true`. Nothing is flushed.

| ID | Title | Expected |
|---|---|---|
| RD-API-01 | Session lifecycle | register, login x2, rotation (replay 401), logout, double logout, reset revokes every session |
| RD-API-02 | BE-024 corrupted per-user index key | login, logout, reset are 503 (never 500), no stray token key, the password is unchanged, the SAME reset token works exactly once after repair |
| RD-API-03 | Concurrent refresh | exactly one winner |
| RD-API-04 | No plaintext in Redis | no e-mail local part, password or refresh token in keys/values |
| LK-API-xx / OT-API-xx | Lockout and cooldown on real Redis | same cases as memory |

## 12. Still manual / not automatable

* LI-MAN-01, LI-MAN-02, LO-MAN-01 (see section 6).
* BE-025 (revoke script is not Redis-Cluster-safe) is documented, not testable on a single Redis.
* BE-028 / BE-030 are documentation items.
