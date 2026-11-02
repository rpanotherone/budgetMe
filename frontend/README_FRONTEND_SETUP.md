# BudgetMe Frontend Setup

## Prerequisites

Install Flutter and make sure these commands work:

```text
flutter --version
dart --version
```

## Install Dependencies

```text
flutter pub get
```

## Local Run

Android emulator (default base URL; the define is optional):

```text
flutter run --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

iOS simulator / desktop / web (default base URL; the define is optional):

```text
flutter run --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://localhost:8080
```

Physical device:

```text
flutter run --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://YOUR_MACHINE_IP:8080
```

## Configuration Keys

```text
APP_ENV=local | dev | staging | prod  (unset = local; any unknown value is treated as prod, logs off)
API_BASE_URL=   (optional; default http://10.0.2.2:8080 on Android, http://localhost:8080 elsewhere)
API_CONNECT_TIMEOUT_MS=15000
API_RECEIVE_TIMEOUT_MS=15000
ENABLE_NETWORK_LOGS=   (optional; default true for APP_ENV=local, false otherwise; NEVER active in release builds or prod, whatever is set; credentials and PII (email, phone, names, ids) are redacted)
```

## Web deep links use the hash form

The web build uses hash URLs and always boots through `/splash` (session restore, then redirect). Path-style deep links
such as `http://localhost:8081/profile` are therefore ignored (you land on the default route); use the hash form instead:
`http://localhost:8081/#/profile`. This is a deliberate choice: the URL strategy is not switched to path URLs (that would
also need server-side rewrites for every route).

While the session is restored the requested location is carried on the splash route (`/splash?from=...`) and restored
afterwards, so a web reload on `/#/register?mode=login` (the login form) or an authenticated deep link such as `/#/profile`
survives; targets the user may not open (e.g. a protected page while signed out) fall back to the normal entry point.
If the server cannot be reached at startup while tokens are stored, the app shows the login form with a "Can't reach the
server" banner and a Retry action; the stored session is left untouched.

## Appearance (theme mode)

The app follows the device (System default) until the user picks Light or Dark in Profile > Preferences > Appearance.
The choice is stored with `shared_preferences` under `budgetme.themeMode` and read before the first frame; on web
`index.html` pre-paints the page colour from `localStorage` (`flutter.budgetme.themeMode`) or `prefers-color-scheme`.

## Tests

Run as two separate commands (`flutter pub get` may exit non-zero on Windows without Developer Mode; that is harmless):

```text
flutter analyze
flutter test
```

Widget/golden tests load the real Roboto and Material icon fonts from the Flutter SDK (`FLUTTER_ROOT`, set by the
`flutter` tool). The dark goldens in `test/core/theme/goldens` must match; regenerate them only for an intended dark
change: `flutter test --update-goldens test/core/theme/dark_goldens_test.dart`.

## Previewing mock states

In non-release builds `?mock=loading|empty|error|overBudget|data` on `/home` and `/transactions` shows that state, for
example `http://localhost:8096/#/home?mock=overBudget`.


## Windows: stale web plugin registrant (FE-028 / FE-065)

If `flutter pub get` exits non-zero (Windows without Developer Mode enabled), `flutter build web` can silently reuse an OLD generated plugin registrant and ship a web build without newly added plugins (symptom: `MissingPluginException` in the browser console, for example the Appearance choice never saves). Before building web after adding or upgrading any plugin dependency, run `rm -rf frontend/.dart_tool/flutter_build` (or `flutter clean`) and then build. Enabling Windows Developer Mode removes the root cause.
