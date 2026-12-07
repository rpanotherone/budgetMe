# Spenticals browser e2e (login / logout)

Playwright specs that drive the **Flutter web build** against a real backend. Test-case IDs (`LI-E2E-xx`, `LO-E2E-xx`,
`SE-E2E-xx`, `CO-E2E-xx`) refer to `docs/TEST_CASES_LOGIN_LOGOUT.md`.

Prerequisites (Windows): Flutter SDK, JDK 21, Node 20+, Google Chrome (the specs use `channel: 'chrome'`; set
`E2E_BROWSER_CHANNEL=` (empty) to use Playwright's bundled Chromium after `npx playwright install chromium`), and a
PostgreSQL you may create a scratch database in.

All commands are PowerShell; adjust ports with the variables shown (defaults: backend **8088**, web **8098**).

## 1. Build the web app (points at the test backend)

```powershell
cd frontend
flutter build web --profile `
  --dart-define=APP_ENV=local `
  --dart-define=API_BASE_URL=http://localhost:8088 `
  --dart-define=ENABLE_NETWORK_LOGS=true
```

`--profile` is deliberate: network logging is never active in release builds, and the console-hygiene spec
(`CO-E2E-01`) is only meaningful when the redacting network logger is on. A `--release` build also passes every other
spec.

## 2. Start the backend (in-memory session stores, dev codes exposed)

Create a scratch database once (never use your own data DB):

```powershell
$env:PGPASSWORD = "root"
psql -h localhost -U postgres -c "CREATE DATABASE spenticals_e2e_login"
```

Then (new terminal, from the repo root; `mvn -DskipTests package` once if `backend/target/*.jar` does not exist):

```powershell
$env:DB_URL = "jdbc:postgresql://localhost:5432/spenticals_e2e_login"
$env:DB_USERNAME = "postgres"; $env:DB_PASSWORD = "root"
$env:SPENTICALS_STORES_TYPE = "memory"        # no Redis needed; state is lost on restart
$env:EXPOSE_DEV_CODES = "true"              # OTP / reset codes are shown in the UI (specs read them)
$env:JWT_SECRET = "e2e-secret-e2e-secret-e2e-secret-1234"
$env:CORS_ALLOWED_ORIGINS = "http://localhost:[*]"
$env:RATE_LIMITER_ENABLED = "false"
$env:SERVER_PORT = "8088"
java -jar backend\target\spenticals-backend-0.0.1-SNAPSHOT.jar
```

Wait for `http://localhost:8088/actuator/health` to answer `UP`.

## 3. Run the specs

```powershell
cd frontend\e2e
npm install            # pins @playwright/test 1.64.0
npx playwright test
```

`playwright.config.js` starts its own tiny static server (`serve.js`) for `..\build\web` on port 8098
(`E2E_WEB_PORT`, `E2E_WEB_DIR` override). Backend URL for the API helper: `E2E_API_URL`
(default `http://localhost:8088/api/v1`).

Every spec registers its own account with a unique e-mail/phone, so specs are independent and re-runnable against the
same backend. Workers are fixed to 1.

## 4. Slow, opt-in spec: expired access token auto-refresh

`specs/token-refresh.slow.spec.js` needs the access token to really expire, so restart the backend of step 2 with

```powershell
$env:JWT_ACCESS_TOKEN_TTL_MINUTES = "1"
```

and run (about 2-3 minutes):

```powershell
$env:E2E_SLOW = "1"
npx playwright test token-refresh
```

Without `E2E_SLOW=1` the file is skipped. If the backend TTL is not 1 minute the spec skips itself with a message.

## 5. Clean up

Stop the java process, then:

```powershell
psql -h localhost -U postgres -c "DROP DATABASE spenticals_e2e_login WITH (FORCE)"
```

## How the helpers work (`helpers/flutter.js`)

* Flutter web paints to a canvas; the DOM only gets a semantics tree after the invisible `flt-semantics-placeholder` is
  clicked (`enableSemantics`).
* Text fields cannot be `fill()`ed: `fillField` clicks the field's rectangle (focusing the real editable), selects all
  and types with the keyboard.
* Session material lives in `localStorage` (flutter_secure_storage web); `sessionKeys` lists keys that look like
  tokens/ids, which must be empty after logout (only the onboarding flag may remain).
* Offline cases use `context.route(..., abort)` instead of stopping the backend.
