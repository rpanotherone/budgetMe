# Spenticals UI e2e specs (Playwright)

Browser specs for the Flutter **web release build**: layout at 8 widths + landscape, accessibility (axe + semantics DOM),
navigation, forms/states, console hygiene, performance smoke and visual baselines. Specs are independent (each registers
its own unique user through the UI); nothing in this folder touches a real database or the owner's data.

Flutter web draws to a canvas, so the specs enable Flutter's semantics tree first (click the hidden "Enable
accessibility" placeholder) and then use ARIA roles. Text fields are disabled until focused: click, then type
(`helpers.fillField` does this).

## Run (Windows, PowerShell)

1. Backend (own scratch DB, in-memory stores, dev OTP shown, rate limiter off):

```powershell
cd backend
mvn -DskipTests package
$env:DB_URL="jdbc:postgresql://localhost:5432/spenticals_uitests_1"; $env:DB_USERNAME="postgres"; $env:DB_PASSWORD="<password>"
$env:SPENTICALS_STORES_TYPE="memory"; $env:RATE_LIMITER_ENABLED="false"; $env:EXPOSE_DEV_CODES="true"; $env:SERVER_PORT="8089"
java -jar target\spenticals-backend-0.0.1-SNAPSHOT.jar
```

(create the empty database `spenticals_uitests_1` first; drop it afterwards.)

2. Web build pointing at that backend, served statically with an index.html fallback:

```powershell
cd frontend
flutter build web --release --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://localhost:8089
node e2e-ui\serve.js build\web      # listens on http://127.0.0.1:8099
```

3. Specs:

```powershell
cd frontend\e2e-ui
npm install
npx playwright install chromium firefox webkit      # once (Edge/Chrome channels use the installed browsers)
$env:UI_SHOT_DIR="C:\temp\spenticals-ui-shots"          # screenshots are kept OUTSIDE the repo
npx playwright test --project=chrome                  # or: chromium | msedge | firefox | webkit
```

Environment variables: `UI_BASE_URL` (default `http://localhost:8099`), `UI_API_URL` (default `http://localhost:8089`),
`UI_SHOT_DIR` (default `e2e-ui/test-results/shots`, git-ignored).

Known production bugs are asserted by the spec that exposes them; such specs are marked `test.fixme` via
`KNOWN` in `helpers.js` with the bug id (see `docs/UI_TEST_REPORT.md` and `BUG_TRACKER.md` section B). Remove the entry when the
bug is fixed so the test runs again.

Specs: `layout`, `a11y`, `navigation`, `forms`, `console-perf-visual` (all under `specs/`).
