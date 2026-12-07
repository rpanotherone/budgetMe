# Spenticals Backend Design - Version 1

## Purpose

This document captures the first high-level backend design for Spenticals. The goal is to build a scalable, maintainable financial management system without overcomplicating the first version.

The recommended starting architecture is a modular monolith using Spring Boot. Each business area will be designed as an independent internal module with clear package boundaries. This keeps development fast while allowing future extraction into separate services if scale or team ownership requires it.

## High-Level Architecture

```text
Client Applications
  |
  | HTTPS + JWT Token
  v
API Gateway / Security Layer
  - Spring Security
  - JWT authentication
  - OAuth2 login support
  - Rate limiter
  - Request validation
  - CORS handler
  - Audit logger
  |
  | Internal service calls
  v
Business Logic Layer
  - User Service
  - Category Service
  - Budget Service
  - Expense Service
  - Investment Service
  - Borrow/Repay Service
  - Group Service
  - Notification Service
  - AI/Analytics Service
  - Sync Service
  - Rules Engine
  |
  | JPA / JDBC
  v
Data Layer
  - PostgreSQL as primary database
  - Redis for cache, sessions, tokens, and rate limiting
  - Amazon S3 / MinIO for attachments and files
  - TimescaleDB extension for time-series analytics
  |
  | External SDKs / APIs
  v
External Integrations
  - SMTP email
  - WhatsApp Business API
  - SMS gateway such as Twilio or MSG91
  - Firebase FCM push notifications
  - Payment gateway
  - OpenAI / ML API
```

## Architecture Decision

Spenticals should start as a modular monolith instead of separate deployable microservices.

This gives us:

- A simpler first deployment model.
- Faster local development.
- Strong transaction support across related financial operations.
- Clear module boundaries that can later become service boundaries.
- Less operational overhead while the product model is still evolving.

Future microservice extraction should happen only when a module has a strong reason to scale, deploy, or evolve independently.

## Proposed Package Structure

```text
com.spenticals
  SpenticalsApplication
  auth
  users
  categories
  budgets
  expenses
  investments
  borrowrepay
  groups
  notifications
  analytics
  sync
  rules
  common
  config
  infrastructure
```

Each business module should generally follow this structure:

```text
module
  controller
  service
  repository
  dto
  entity
  mapper
  validator
```

Example:

```text
categories
  controller
    CategoryController
  service
    CategoryService
    CategoryServiceImpl
  repository
    CategoryRepository
  dto
    CategoryCreateRequest
    CategoryUpdateRequest
    CategoryResponse
  entity
    Category
  mapper
    CategoryMapper
  validator
    CategoryValidator
```

## Security Layer

The security layer should be built with Spring Security.

Version 1 should support:

- JWT-based API authentication.
- Short-lived access tokens.
- Refresh token flow.
- Role and permission support.
- Password hashing with a strong one-way algorithm.
- OAuth2-ready design for future Google, Apple, or social login.
- CORS configuration per environment.
- Rate limiting for authentication and sensitive APIs.
- Central request validation.
- Audit logging for sensitive actions.

Security-sensitive actions should include:

- Login attempts.
- Token refresh.
- Password changes.
- User profile changes.
- Category, budget, and expense changes.
- Group membership changes.
- Borrow/repay changes.
- Payment-related actions.

## Business Modules

### User Service

Owns user registration, login identity, profiles, preferences, and account status.

### Category Service

Owns income and expense categories. This should support user-defined categories and system-defined defaults.

### Budget Service

Owns budget planning, budget limits, budget periods, and budget status.

### Expense Service

Owns expense creation, expense updates, receipts, notes, and expense categorization.

### Investment Service

Owns investments, investment tracking, portfolio summaries, and related analytics.

### Borrow/Repay Service

Owns borrowing, lending, repayment records, due dates, and settlement status.

### Group Service

Owns shared groups, group members, shared expenses, and access rules.

### Notification Service

Owns email, SMS, WhatsApp, and push notification dispatch. It should be async-friendly.

### AI/Analytics Service

Owns insights, recommendations, predictions, summaries, and OpenAI or ML API integration.

### Sync Service

Owns device sync, offline changes, conflict handling, and data consistency rules.

### Rules Engine

Owns configurable rules such as spending alerts, category automation, budget thresholds, and recurring logic.

## Data Layer

### PostgreSQL

PostgreSQL is the primary system of record.

Use it for:

- Users.
- Categories.
- Budgets.
- Expenses.
- Investments.
- Borrow/repay records.
- Groups.
- Audit records.
- Notification records.

### Redis

Redis should be used for short-lived and high-speed data.

Use it for:

- Rate limiting counters.
- Refresh/session token lookups if required.
- OTPs.
- Idempotency keys.
- Frequently used master/configuration data.
- Short-lived analytics cache.

### S3 / MinIO

Object storage should be used for files.

Use it for:

- Expense receipts.
- Profile images.
- Exported reports.
- Attachments.

### TimescaleDB

TimescaleDB should be considered for analytics-heavy time-series queries after the core budget and expense flows are stable.

Initial development can use normal PostgreSQL tables with proper indexes.

## External Integrations

External integrations should be isolated inside infrastructure adapters instead of being called directly from business services.

Examples:

- Email adapter for SMTP.
- WhatsApp adapter for WhatsApp Business API.
- SMS adapter for Twilio or MSG91.
- Push adapter for Firebase FCM.
- Payment adapter for payment gateway APIs.
- AI adapter for OpenAI or ML APIs.

This keeps the business layer independent from vendor-specific SDKs.

## Dynamic Configuration and Integrations

Connections and external integrations should be configured dynamically through Spring Boot configuration instead of hard-coded values.

Version 1 uses startup-time dynamic configuration:

- Environment-specific YAML files.
- Environment variable overrides.
- Strongly typed `@ConfigurationProperties`.
- Interface-based infrastructure adapters.
- Disabled/no-op providers for integrations that are not enabled yet.
- Fail-fast behavior when an unsupported provider is configured.

The base configuration files are:

```text
src/main/resources/application.yml
src/main/resources/application-local.yml
```

Configuration values should follow this shape:

```text
spring.datasource.*
spring.data.redis.*
spenticals.security.*
spenticals.storage.*
spenticals.notification.email.*
spenticals.notification.sms.*
spenticals.notification.whatsapp.*
spenticals.notification.push.*
spenticals.payment.*
spenticals.ai.*
```

Business services must depend on internal interfaces only:

```text
StorageClient
EmailClient
SmsGateway
WhatsappGateway
PushNotificationGateway
PaymentGateway
AiClient
```

They must not call vendor SDKs directly.

Provider examples:

```text
STORAGE_PROVIDER=disabled | minio | s3
EMAIL_PROVIDER=disabled | smtp
SMS_PROVIDER=disabled | twilio | msg91
WHATSAPP_PROVIDER=disabled | whatsapp-business
PUSH_PROVIDER=disabled | firebase
PAYMENT_PROVIDER=disabled | razorpay | stripe
AI_PROVIDER=disabled | openai
```

Secrets must not be committed to source control. They should come from:

- Environment variables.
- Local `.env` files for developer machines.
- Docker secrets.
- Kubernetes secrets.
- AWS Secrets Manager or Vault in production.

Future runtime dynamic configuration can be added with an `integration_config` database table, Redis caching, and an admin API to reload provider settings without restarting the app.

## Scalability Rules

The system should follow these rules from the beginning:

- Keep DTOs separate from entities.
- Do not expose JPA entities directly from controllers.
- Put transaction boundaries at the service layer.
- Use pagination for list APIs.
- Use explicit indexes for common query paths.
- Use soft delete where business history matters.
- Add `created_at` and `updated_at` to core tables.
- Add `created_by` and `updated_by` where user-level audit matters.
- Keep external API calls outside core database transactions.
- Use async processing for notifications, audit events, analytics, and heavy report generation.
- Prefer clear module boundaries over shared global logic.
- Use JDBC for heavy reports or bulk operations when JPA becomes inefficient.

## First Build Order

The recommended implementation order is:

1. Convert project into a proper Spring Boot application.
2. Add common response, error handling, validation, and configuration structure.
3. Build authentication and user foundation.
4. Build Category Master.
5. Build Budget module.
6. Build Expense module.
7. Build Borrow/Repay module.
8. Build Group module.
9. Add Notification module.
10. Add Analytics and AI capabilities.
11. Add Sync module.
12. Add Rules Engine.

## Version 1 Direction

For the next development step, the backend should be reshaped into this base structure:

```text
src/main/java/com/spenticals
  SpenticalsApplication.java
  common
  config
  auth
  users
  categories
```

After that, Category Master should be rebuilt from scratch as the first real business module. Its structure will become the reference pattern for the rest of the backend.
