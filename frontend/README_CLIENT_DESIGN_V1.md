# Spenticals Flutter Client Design - Version 1

## Purpose

This document captures the first low-level design for the Spenticals mobile client. The client will be built with Flutter so the same codebase can support Android and iOS.

The client should be mobile-first, modular, offline-ready, and aligned with the backend module boundaries.

## Architecture Style

Spenticals mobile should use a clean modular architecture:

```text
UI Layer
  - Pages
  - Widgets
  - Navigation

State Layer
  - Riverpod providers
  - Feature controllers

Domain Layer
  - Entities
  - Repository contracts
  - Use cases

Data Layer
  - Repository implementations
  - Remote data sources
  - Local data sources
  - API models

Infrastructure Layer
  - HTTP client
  - Secure storage
  - Local database
  - Sync engine
  - Notifications
```

## Recommended Tech Stack

```text
Framework: Flutter
Language: Dart
State management: Riverpod
Routing: go_router
HTTP client: Dio
Secure storage: flutter_secure_storage
Local database: Drift
Models: freezed + json_serializable
Environment config: dart-define or flutter_dotenv
Charts: fl_chart
Push notifications: firebase_messaging
File/image picking: image_picker and file_picker
```

Preferred starting stack:

```text
Riverpod + go_router + Dio + flutter_secure_storage + Drift
```

## Proposed Folder Structure

```text
lib
  app
    spenticals_app.dart
    bootstrap.dart
    router.dart
    theme.dart

  core
    config
    constants
    errors
    network
    notifications
    security
    storage
    sync
    utils
    widgets

  features
    auth
    users
    groups
    categories
    plans
    budgets
    transactions
    investments
    loans
    notifications
    analytics
    settings
```

Each feature should generally follow:

```text
feature
  data
    datasources
    models
    repositories
  domain
    entities
    repositories
    usecases
  presentation
    controllers
    pages
    widgets
```

Example:

```text
features/auth
  data
    datasources
      auth_local_datasource.dart
      auth_remote_datasource.dart
    models
      auth_token_model.dart
      login_request_model.dart
      register_request_model.dart
    repositories
      auth_repository_impl.dart
  domain
    entities
      auth_session.dart
      current_user.dart
    repositories
      auth_repository.dart
    usecases
      login_user.dart
      logout_user.dart
      refresh_token.dart
      register_user.dart
      send_otp.dart
      verify_otp.dart
  presentation
    controllers
      auth_controller.dart
    pages
      forgot_password_page.dart
      login_page.dart
      otp_page.dart
      register_page.dart
      reset_password_page.dart
    widgets
```

## App Flow

```text
Launch App
  |
  v
Splash / Bootstrap
  |
  v
Read secure token storage
  |
  +-- No token -----------------> Login
  |
  +-- Access token valid -------> Home
  |
  +-- Access token expired
        |
        v
      Refresh token
        |
        +-- Success ------------> Home
        |
        +-- Failure ------------> Login
```

## Auth API Mapping

```text
POST /api/v1/auth/register
  -> RegisterPage

POST /api/v1/auth/login
  -> LoginPage

POST /api/v1/auth/otp/send
  -> OtpPage

POST /api/v1/auth/otp/verify
  -> OtpPage

POST /api/v1/auth/password/forgot
  -> ForgotPasswordPage

POST /api/v1/auth/password/reset
  -> ResetPasswordPage

POST /api/v1/auth/refresh-token
  -> AuthInterceptor

POST /api/v1/auth/logout
  -> Logout action

GET /api/v1/users/me
  -> Session bootstrap and ProfilePage

PUT /api/v1/users/me
  -> EditProfilePage
```

## Network Layer

The app should use Dio with interceptors.

```text
DioClient
  |
  +-- AuthInterceptor
  |     - Adds Authorization header
  |     - Refreshes token on 401
  |     - Retries the failed request once
  |
  +-- ErrorInterceptor
  |     - Converts backend errors into app exceptions
  |
  +-- LoggingInterceptor
        - Enabled only in local/dev builds
```

Business features must not call Dio directly. They should call repositories, and repositories should call remote data sources.

## Secure Storage

Use secure storage for sensitive client data:

```text
access_token
refresh_token
user_id
token_expiry
```

Do not store tokens in normal shared preferences.

## Local Database

Use Drift for structured offline data.

Initial local tables:

```text
users
groups
group_members
plans
categories
budget_allocations
transactions
investments
loans
notifications
sync_queue
```

The local database should support:

- Offline reads.
- Optimistic UI updates.
- Background sync.
- Dashboard queries.
- Pending change tracking.

## Offline Sync

For create, update, and delete operations:

```text
User action
  |
  v
Write local DB immediately
  |
  v
Add item to sync_queue
  |
  v
Update UI
  |
  v
Background sync pushes changes
  |
  v
Mark synced, failed, or conflicted
```

Suggested `sync_queue` fields:

```text
id
entity_type
entity_id
operation
payload_json
status
retry_count
created_at
last_attempt_at
error_message
```

## First Screens

Version 1 should start with:

```text
SplashPage
LoginPage
RegisterPage
OtpPage
ForgotPasswordPage
ResetPasswordPage
HomeShell
ProfilePage
EditProfilePage
```

## Build Order

Recommended implementation order:

1. Create Flutter project inside `frontend`.
2. Add base folder structure.
3. Add theme and app bootstrap.
4. Add routing with `go_router`.
5. Add environment configuration.
6. Add Dio network client.
7. Add secure token storage.
8. Build Auth feature.
9. Build User Profile feature.
10. Add Drift local database.
11. Build Category feature.
12. Build Plan, Budget, and Transaction features.
13. Add offline sync queue.
14. Add notifications.
15. Add dashboard and analytics.

## Design Rules

- Keep API models separate from domain entities.
- Keep UI widgets free from raw HTTP calls.
- Keep token handling inside the core security/network layer.
- Use repositories as the boundary between domain and data layers.
- Use local database first for offline-capable features.
- Keep each feature independently understandable.
- Prefer small, focused use cases over large feature services.
- Handle loading, empty, error, and offline states for every screen.

## Version 1 Direction

The next step is to scaffold the Flutter app and create the base folder structure:

```text
frontend
  lib
    app
    core
    features
```

Then implement the Auth screens and API wiring against the backend endpoints.
