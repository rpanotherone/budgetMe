# Spenticals: MVP scope and next-phase plan

Agreed with the owner on 2026-11-30. Module numbers match `PROGRESS_TRACKER.md`.

> **Changed 2026-12-09:** offline and online profiles, with upgrade from offline to online. See
> `PROFILE_MODES_PLAN.md`. It replaces module 13 (offline sync) as planned here.

## 1. MVP (what we ship first)
A person can sign in, belong to a group, set a monthly budget by category, record spending and see what is left.

| Order | Module | State |
|-------|--------|-------|
| done | 0.x Auth, secrets, migrations, Docker, Redis stores, session handling (P0) | Merged |
| done | UI redesign v2 (24 screens, tested) | Merged |
| done | 1 Groups (backend + screens, tested live) | Merged |
| done | 2 Categories (backend + screens, tested live) | Merged |
| done | 3+4 Plans and Budget allocations + summary (backend + screens, tested live) | Merged |
| in progress | 5 Transactions / expenses | Backend being built |
| then | 6 Home dashboard on real data | Not started |
| last | 17-lite Production readiness for MVP | Not started |

### MVP launch gating (decisions to apply before release)
- Screens whose backend is not built yet run on sample data. At MVP launch they must be hidden or clearly labelled "Coming soon", never show fake numbers as real: Reports, Notifications, Loans, Investments, Recurring, Rules, Insights, Receipt, Export, Sync, Group split.
- Add expense and Home keep working on real data once modules 5 and 6 land.

### Module 5 Transactions (MVP): proposed scope
- Backend: one table with INCOME or EXPENSE type (owner decision), per-group, linked to the month's plan and a category; create, edit, delete (soft delete: add the marker and update `PlanSpendRepository.spentByCategory`, see backlog B-7), list with filters (date range, category, type, text search) and paging, totals for a range.
- Frontend: Activity screen and Add expense on the real API; Receipt link and recurring flag stay as "coming soon" until phase 2.
- Roles: ADMIN/EDITOR write, VIEWER read; same tenancy and 404 rules as Groups.

### Module 6 Home dashboard (MVP): proposed scope
- Backend: one summary endpoint (budget left, spent, income, top categories, recent transactions, alerts that crossed their threshold).
- Frontend: Home on real data; the AI insight card stays hidden until phase 2.

### 17-lite Production readiness (MVP minimum)
Rate limiting on auth and write endpoints, audit log for security events, Swagger/OpenAPI, Dockerfile + compose for the backend, CI (backend `mvn test` with Postgres and Redis, Flutter analyze + test + web build), the Redis-live and registration-failure tests from the backlog (G-7, G-8), a backup/restore note, error monitoring hook, a release checklist. Full module 17 (coverage gates, load testing, hardening review) stays in phase 2.

## 2. Next phase (after the MVP)
Grouped by theme, in the order I recommend. Each module follows the same flow as Groups and Categories: backend + tests, merge, screens + tests, live check, merge.

| Phase | Module | Why this order | Size |
|-------|--------|----------------|------|
| 2A Money tracking | 7 Notifications (in-app first, then push, then email), starting with budget alert thresholds that already exist | Uses plans and transactions; first visible value after MVP | M |
| 2A | 9 Reports + export | Reads transactions and plans; CSV first, then Excel and PDF | M |
| 2A | 8 Recurring + group splits | Needs transactions; splits need groups (done) | L |
| 2A | 10 Receipt uploads | Needs transactions plus file storage and size/type validation | M |
| 2B Wealth | 11 Loans (EMIs, repayments) | Independent, links to recurring | M |
| 2B | 12 Investments (portfolio, SIPs) | Independent; reuses recurring for SIPs | M |
| 2C Smart | 14 Rules engine | Needs transactions and categories | M |
| 2C | 15 AI insights | Needs a few months of real data and the rules engine | L |
| 2D Platform | 13 Offline sync | Large and cross-cutting; best after the core data model is stable | L |
| 2D | 16 SMS/WhatsApp OTP, configurable dashboard widgets, other extras | Provider accounts and costs needed | M |
| 2D | 17 Full production readiness | Final hardening pass before wider release | M |

Size is a rough guide: S about 1-2 days of agent work, M about 3-5, L about a week or more, not counting your review time.

### Backlog carried into phase 2
- `docs/POST_MVP_BACKLOG.md`: Groups G-1..G-8, UI redesign U-1..U-5 (design review of text hierarchy, 48 px toggle, Add expense Save state, mockup gaps, sample-data consistency), Categories C-1..C-5, Plans/Budgets B-1..B-7.
- Error codes in API responses (the app currently tells some 404s apart by message wording).
- Platform checks: real phone/emulator run (only Chrome so far).

### Decisions I will need from you in phase 2
- Which wealth features matter to your users first (Loans or Investments).
- AI insights: which model/provider and budget, and what data may leave the device.
- SMS/WhatsApp OTP: provider choice and monthly cost cap.
- Offline sync: conflict rule (last write wins, or ask the user).
