# BudgetMe Frontend Architecture

Last updated: 2026-07-16

This is the living architecture note for the BudgetMe Flutter frontend. Keep this file updated whenever frontend structure, navigation, state management, data flow, API integration, or major UI conventions change.

## Project Location

```text
D:\allData\projects\BudjetMe\frontend
```

The frontend is a Flutter application that lives beside the Spring Boot backend:

```text
BudjetMe/
  backend/
  frontend/
  resources/
```

## Current Stack

```text
Framework: Flutter
Language: Dart
State management: Riverpod
Routing: go_router
HTTP client: Dio
Secure storage: flutter_secure_storage
SVG support: flutter_svg
Date/number formatting: intl
Design system: custom BudgetMe widgets and theme tokens
```

The current dependency list is defined in `pubspec.yaml`.

## High-Level Architecture

The frontend currently follows a feature-first modular architecture:

```text
lib/
  main.dart

  app/
    bootstrap.dart
    budgetme_app.dart
    router.dart
    theme.dart

  core/
    config/
    network/
    security/
    theme/
    widgets/

  features/
    auth/
    budgets/
    categories/
    exports/
    groups/
    home/
    icons/
    investments/
    loans/
    notifications/
    onboarding/
    reports/
    splash/
    sync/
    transactions/
    users/
```

The implemented code is not yet a full clean-architecture split for every feature. At this stage, most feature folders contain presentation pages only, while auth and users have more complete data/state wiring.

## App Startup Flow

Application startup is intentionally small and centralized:

```text
lib/main.dart
  -> bootstrap()
    -> WidgetsFlutterBinding.ensureInitialized()
    -> ProviderScope
    -> BudgetMeApp
      -> MaterialApp.router
      -> appRouter
```

Relevant files:

```text
lib/main.dart
lib/app/bootstrap.dart
lib/app/budgetme_app.dart
lib/app/router.dart
lib/app/theme.dart
```

`ProviderScope` is installed at the root so all Riverpod providers are available throughout the app.

## Routing

Routing is centralized in `lib/app/router.dart` using `go_router`.

Current initial route:

```text
/
```

Current route map:

```text
/                 onboarding
/register         register
/otp              otp
/forgot-password  forgot-password
/profile          profile
/home             home
/budget-plan      budget-plan
/add-expense      add-expense
/transactions     transactions
/sync-status      sync-status
/notifications    notifications
/investments      investments
/loans            loans
/groups           groups
/categories       categories
/reports          reports
/export           export
/icon-manager     icon-manager
```

At the moment, route protection is not implemented in the router. Auth state exists, but unauthenticated redirects and token-expiry routing rules still need to be wired into `GoRouter`.

## Core Layer

The `core` folder contains shared infrastructure and reusable UI primitives.

### Config

Location:

```text
lib/core/config/
```

Responsibilities:

- Read compile-time environment values from `String.fromEnvironment`, `int.fromEnvironment`, and `bool.fromEnvironment`.
- Build an `AppConfig` object.
- Expose config through `appConfigProvider`.

Supported keys:

```text
APP_ENV
API_BASE_URL
API_CONNECT_TIMEOUT_MS
API_RECEIVE_TIMEOUT_MS
ENABLE_NETWORK_LOGS
```

Default API base URL is platform-aware: Android uses `http://10.0.2.2:8080` (emulator host alias); iOS simulator, desktop and web use `http://localhost:8080`. `--dart-define=API_BASE_URL=...` always overrides it.

`ENABLE_NETWORK_LOGS` defaults to `true` only when `APP_ENV=local` and `false` for dev/staging/prod; it is forced off in prod. When enabled, Authorization headers and sensitive body fields (password, token, accessToken, refreshToken, otp, devOtp, devResetToken) are redacted.

### Network

Location:

```text
lib/core/network/
```

Main files:

```text
api_endpoints.dart
dio_provider.dart
```

`dioProvider` creates a configured Dio instance using `AppConfig`:

- `baseUrl`
- connect timeout
- receive timeout
- JSON content type
- JSON response type
- optional request/response logging

`ApiEndpoints` centralizes backend endpoint paths.

Current endpoint constants:

```text
/api/v1/auth/register
/api/v1/auth/login
/api/v1/auth/otp/send
/api/v1/auth/otp/verify
/api/v1/auth/password/forgot
/api/v1/auth/password/reset
/api/v1/auth/refresh-token
/api/v1/auth/logout
/api/v1/users/me
```

Current limitation: there is no global auth interceptor yet. Authenticated calls manually pass the bearer token from repositories.

### API Error Messages

Location:

```text
lib/core/network/api_error_message.dart
```

`apiErrorMessage()` converts technical network exceptions into user-facing text. It extracts backend response messages from the standard API response shape:

```text
{
  "success": false,
  "message": "...",
  "data": null
}
```

Auth screens should use this formatter instead of displaying `error.toString()` or raw `DioException` text. Known validation messages can be mapped to friendlier wording, such as converting `password size must be between 8 and 100` to `Password must be between 8 and 100 characters.`

### Security

Location:

```text
lib/core/security/
```

Responsibilities:

- Provide secure storage.
- Define token storage keys.
- Store sensitive auth/session data outside normal shared preferences.

Current token keys:

```text
access_token
refresh_token
token_expiry
user_id
```

### Theme

Location:

```text
lib/core/theme/
```

The app uses a dark BudgetMe theme built around custom color, radius, spacing, and text-style tokens.

Theme token files:

```text
app_colors.dart
app_radius.dart
app_spacing.dart
app_text_styles.dart
app_theme.dart
```

`lib/app/theme.dart` currently exposes `buildLightTheme()`, but it delegates to the dark BudgetMe theme. The function name and actual brightness are inconsistent and should eventually be cleaned up.

### Shared Widgets

Location:

```text
lib/core/widgets/
```

Reusable widget groups:

```text
brand/
buttons/
display/
inputs/
layout/
master/
navigation/
progress/
settings/
```

Examples:

```text
BmButton
BmCard
BmPill
BmTextField
BmOtpBoxes
BmScreen
BmBottomNav
BmStepIndicator
BmLogo
BmSettingsTile
```

These widgets form the current lightweight design system.

## Feature Layer

Features are grouped by product domain under `lib/features`.

Current feature folders:

```text
auth
budgets
categories
exports
groups
home
icons
investments
loans
notifications
onboarding
reports
splash
sync
transactions
users
```

Most features currently use this minimal shape:

```text
feature/
  presentation/
    pages/
```

More complete features use:

```text
feature/
  application/
  data/
  presentation/
```

The intended long-term feature shape from the design document is:

```text
feature/
  data/
    datasources/
    models/
    repositories/
  domain/
    entities/
    repositories/
    usecases/
  presentation/
    controllers/
    pages/
    widgets/
```

That long-term clean architecture split has not been fully implemented yet.

## Auth Feature

Location:

```text
lib/features/auth/
```

Current structure:

```text
auth/
  application/
    auth_session_controller.dart
  data/
    auth_models.dart
    auth_repository.dart
  presentation/
    pages/
      forgot_password_page.dart
      otp_page.dart
      register_page.dart
```

Auth is currently the most complete feature.

### Auth Session Controller

`AuthSessionController` is an `AsyncNotifier<UserProfile?>`.

Responsibilities:

- Read access token from secure storage during provider build.
- Load the current user when a stored token exists.
- Register a user.
- Log in with username/password.
- Send OTP verification result into a login session when tokens are returned.
- Refresh tokens.
- Log out.
- Update current user profile.
- Persist access token, refresh token, token expiry, and user id.

Provider:

```text
authSessionControllerProvider
```

### Auth Repository

`AuthRepository` wraps Dio calls for auth and current-user endpoints.

Responsibilities:

- Register.
- Login.
- Send OTP.
- Verify OTP.
- Forgot password.
- Reset password.
- Refresh token.
- Logout.
- Fetch current user.
- Update current user.

Current response parsing expects backend responses in this shape:

```text
{
  "data": {
    ...
  }
}
```

### Current Auth Limitations

- No login page file is currently present, although route docs mention it as a planned screen.
- No reset password page is currently present, although the API method exists.
- Authenticated requests manually attach `Authorization` headers.
- Token refresh is not integrated as a Dio interceptor.
- Router-level auth redirects are not wired yet.
- Error display is only partially standardized. Register now shows inline auth errors; OTP and forgot-password use friendly SnackBar messages.
- Password fields in register/login and reset-password support show/hide toggles through stateful trailing icon buttons.
- Register mode includes a live password strength indicator based on password length and character variety.

## Users Feature

Location:

```text
lib/features/users/
```

Current structure:

```text
users/
  data/
    user_profile.dart
  presentation/
    pages/
      profile_page.dart
```

`UserProfile` is the current client-side user model used by auth session state and profile UI.

## Home and Navigation

Home is implemented in:

```text
lib/features/home/presentation/pages/home_page.dart
```

The current home page is largely static UI using hardcoded dashboard values such as:

- greeting name
- monthly budget amount
- income
- expense
- savings
- top categories
- recent transactions
- AI insight banner

Bottom navigation is implemented in:

```text
lib/core/widgets/navigation/bm_bottom_nav.dart
```

Current bottom nav items:

```text
Home      -> /home
Plans     -> /budget-plan
Txns      -> /transactions
Groups    -> /groups
Profile   -> /profile
```

## Data Flow

The current implemented data flow for auth is:

```text
Page/widget
  -> Riverpod controller/provider
    -> Repository
      -> Dio
        -> Backend API
      -> parsed response model
    -> secure storage, when tokens are involved
  -> AsyncValue state
  -> UI update
```

For many non-auth features, the current data flow is still static:

```text
Page widget
  -> hardcoded display data
```

Those features still need repositories, models, controllers, and backend integration.

## Backend Integration

The frontend is designed to talk to the backend in:

```text
D:\allData\projects\BudjetMe\backend
```

Default local backend URL (Android emulator; other platforms default to `http://localhost:8080`):

```text
http://10.0.2.2:8080
```

For Android emulator, `10.0.2.2` points to the host machine. For iOS simulator or desktop/web, use `localhost` or the appropriate machine IP through `--dart-define=API_BASE_URL=...`.

Example local run:

```text
flutter run --dart-define=APP_ENV=local --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

## Planned Architecture Direction

`README_CLIENT_DESIGN_V1.md` describes the intended target architecture:

```text
UI Layer
  Pages
  Widgets
  Navigation

State Layer
  Riverpod providers
  Feature controllers

Domain Layer
  Entities
  Repository contracts
  Use cases

Data Layer
  Repository implementations
  Remote data sources
  Local data sources
  API models

Infrastructure Layer
  HTTP client
  Secure storage
  Local database
  Sync engine
  Notifications
```

Important planned items that are not fully implemented yet:

- Domain layer per feature.
- Repository contracts.
- Use cases.
- Remote data source classes.
- Local database, planned as Drift.
- Offline sync queue.
- Global Dio auth interceptor.
- Global error interceptor.
- Route guards.
- Dashboard data integration.
- Feature-level loading, empty, error, and offline states.
- Push notifications.
- Charts and analytics.

## Architecture Rules To Preserve

Use these rules for future frontend changes:

- Keep feature-specific UI inside `lib/features/<feature>/presentation`.
- Keep shared UI primitives in `lib/core/widgets`.
- Keep theme tokens in `lib/core/theme`.
- Keep environment configuration in `lib/core/config`.
- Keep endpoint path constants in `lib/core/network/api_endpoints.dart`.
- Keep direct Dio usage out of pages.
- Use repositories as the boundary between UI/application state and backend calls.
- Use `apiErrorMessage()` when presenting API failures to users.
- Store sensitive auth data only through secure storage.
- Prefer Riverpod providers/controllers for app state.
- Add domain/data layering when a feature grows beyond static UI.
- Update this file whenever a meaningful architectural decision or folder responsibility changes.

## Workspace Hygiene

Flutter projects contain both source folders and generated local workspace folders.

Keep these folders because they are part of the app source or platform scaffolding:

```text
android/
assets/
ios/
lib/
linux/
macos/
test/
web/
windows/
```

The platform folders should only be removed if BudgetMe intentionally drops support for that target. For example, removing `windows/`, `linux/`, `macos/`, or `web/` is reasonable only if the app will stay mobile-only and the team agrees to remove desktop/web support.

These files and folders are generated or machine-local and can be cleaned safely:

```text
.dart_tool/
.idea/
build/
budgetme.iml
.flutter-plugins-dependencies
```

They are already covered by `.gitignore` and can be regenerated by Flutter, Dart, or the IDE. If `.dart_tool/` cannot be deleted on Windows, close any running Flutter, Dart, Android Studio, IntelliJ, or VS Code process that may be holding lock files, then retry cleanup.

## Current Implementation Snapshot

As of 2026-07-16:

- Flutter app shell exists.
- Root Riverpod `ProviderScope` exists.
- Centralized `go_router` routing exists.
- Custom dark theme exists.
- Shared BudgetMe UI widgets exist.
- Dio provider exists.
- App config provider exists.
- Secure storage provider exists.
- Auth repository exists.
- Auth session controller exists.
- User profile model exists.
- Auth APIs are wired for register, login, OTP, password reset, refresh, logout, current user, and profile update.
- Auth API errors are converted from raw Dio/backend details into user-facing messages.
- Auth password fields support show/hide visibility toggles where currently implemented.
- Registration password strength updates as the user types.
- Home, transactions, budgets, groups, categories, investments, loans, reports, notifications, sync, export, profile, onboarding, and icon manager screens exist at presentation level.
- Many non-auth screens still use static UI data.

## Update Log

### 2026-07-16

- Added this living frontend architecture document.
- Captured current frontend stack, folder structure, app startup, routing, core layer, feature layer, auth implementation, data flow, backend integration, limitations, and planned architecture direction.
- Documented frontend workspace hygiene rules and the difference between source/platform folders and generated local files.
- Added shared API error message formatting and documented the user-facing auth error handling convention.
- Fixed auth password visibility toggles and documented the behavior.
- Made the registration password strength indicator dynamic and documented the behavior.
