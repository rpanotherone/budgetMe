# Spenticals: next release plan (0.4.0)

Written 2026-12-10. **Status: built on `v_0.0.3`, see section 8.**
Module numbers match `PROGRESS_TRACKER.md`. Builds on `PROFILE_MODES_PLAN.md` (0.3.0, offline and online profiles).

## 1. Goal

0.3.0 lets a person keep a budget and record spending. 0.4.0 makes the app worth opening **every day** without the
person having to remember it: it records the regular things by itself, tells them when a budget is close, and shows
where the money went. Theme: **Money tracking** (phase 2A of `MVP_AND_NEXT_PHASE.md`).

Two kinds of work, in this order:

1. **0.3.x patches**: whatever the team finds while testing 0.3.0. These ship as they are ready and never wait for 0.4.0.
2. **0.4.0 features**: the three modules below.

## 2. The rule that shapes every feature

Every profile is offline (data on the phone) or online (data on the server). So each feature needs **two
implementations behind one screen**: a local one (Drift, runs on the phone) and a server one (Spring). The screens do
not change; the repository underneath does, as it already does for categories, plans and transactions.

Consequences for planning:
- Each module costs about 1.5 times what it did before profile modes. Sizes below include both sides.
- A feature that cannot run on the phone alone (for example email, push from a server) is **online only** and is shown
  to offline profiles with a plain "Go online to use this" line. It is never hidden without a reason and never fake.
- "Go online" must carry the new data too. Each module extends the import (`POST /users/me/import`) and its test, so an
  upgrade never loses recurring rules, notification settings or anything else the module adds.

## 3. Scope of 0.4.0

| Order | Module | Offline profile | Online profile | Size |
|-------|--------|-----------------|----------------|------|
| 1 | 8a Recurring transactions (rent, salary, subscriptions, SIP-style fixed amounts) | Yes. Due items are created when the app opens, for every day missed | Yes. Server creates them on schedule; the app shows them on open | M |
| 2 | 7 Notifications, step 1: budget alerts (80 percent and over-budget, thresholds already exist) and a "recurring item added" notice | Yes. In-app list plus a local phone notification | Yes. In-app list; push is step 2 | M |
| 3 | 9 Reports + export, CSV first | Yes. Month and category totals, trend by month, CSV saved or shared from the phone | Yes. Same screens from server totals; CSV from the server | M |

Why this order: recurring creates the transactions that reports and alerts then read, and it is the single feature that
removes the most typing. Alerts use data that already exists. Reports and export come last because they only read.

### Not in 0.4.0 (and why)
- **8b Group splits**: needs shared groups, which are online only; larger and riskier. Candidate for 0.5.0 together with
  settle-up.
- **Push and email notifications** (module 7, steps 2 and 3): needs a push provider account and cost cap. 0.4.0 ships
  in-app and local notifications only.
- **10 Receipts, 11 Loans, 12 Investments, 14 Rules, 15 AI insights, 16 SMS/WhatsApp OTP**: later phases.
- Screens for these stay hidden in release builds, as in 0.3.0. Nothing shows sample numbers as real.

## 4. Module detail

### 4.1 Recurring transactions
- A rule: type (income or expense), amount, category, note, frequency (daily, weekly, monthly, yearly), start date, optional end date.
- Offline: when the app opens or a profile is unlocked, create every missing occurrence up to today, once each (a stored "last created up to" date per rule, so a restart never duplicates). Monthly on the 31st falls on the last day of shorter months.
- Online: the server runs the same rule once a day (idempotent by rule id and date) and the app only reads. Same month-end rule, covered by the same test table on both sides.
- Created transactions are ordinary transactions marked `recurring_rule_id`; deleting a rule asks whether to keep or remove the future ones only, never past ones.
- Screens: Recurring list and add/edit (a mock screen exists from redesign v2, wired to real data here), a "Repeats monthly" tag on Activity.
- Backend: new migration V8 (`recurring_rule`, `transactions.recurring_rule_id`), scheduled job with a lock so two server instances never both run it.
- Upload: rules and their last-created date are imported; re-import never doubles occurrences.

### 4.2 Notifications, step 1
- Events: a category crosses 80 percent, a category goes over budget, a plan total crosses its limit, a recurring item was added.
- Offline: evaluated on the phone after each change to a transaction; shown in the Notifications screen and as a local phone notification. Needs the notification permission prompt, asked at the first alert, not at start-up.
- Online: the server records the event in a `notification` table when a write crosses a threshold; the app lists them. Mark as read, mark all read.
- One setting per profile: alerts on or off. No per-category tuning yet.
- Reuses the existing threshold logic of plan summaries so the number on Budget and the alert never disagree (one shared rule, tested on both sides).

### 4.3 Reports and export
- Reports: spend by category for a month, income against spend per month for the last 12 months, top categories; week, month and year switch from the approved design.
- Data comes from the existing summary queries; the local side gets the same grouped queries in Drift. A shared test fixture checks both give identical totals.
- Export: CSV of transactions for a date range. Offline: written on the phone and shared with the share sheet (user chooses where it goes; it is not encrypted, as the privacy policy already says for backup files). Online: built by the server and downloaded.
- Excel and PDF stay for a later release.

## 5. Order of work and size

| Step | Work | Size | Done when |
|------|------|------|-----------|
| 0 | Triage 0.3.0 test findings; ship 0.3.1 patches | S, repeats | Tracker has every finding with an owner |
| 1 | Version bump to 0.4.0, branch `v_0.0.3`, design check of Recurring, Notifications, Reports screens against the approved mockups | S | Designs approved, nothing built yet |
| 2 | Recurring: backend + local, then screens | M | Same rule gives the same dates offline and online (shared test table); no duplicates after restart or re-import |
| 3 | Notifications step 1 | M | An alert fires once per crossing, not on every edit; matches the Budget screen number |
| 4 | Reports + CSV export | M | Totals equal the Home and Budget numbers for the same month on both profile types |
| 5 | Upgrade path: import extended and tested for every new table | S | Offline profile with rules, alerts and history goes online with identical totals |
| 6 | Privacy policy, store texts, release checklist, real-phone tests | S | Checklist passes |

Same flow as before: Designer approves, Frontend and Backend build, Testers verify, CTO reviews, commit per module on
the integration branch, nothing pushed unless the owner says.

## 6. Carried-over backlog worth doing in 0.4.0

From `POST_MVP_BACKLOG.md`, small and relevant to these modules:
- T-1 restore of a deleted transaction (reports will make mistakes more visible).
- B-2 / B-7 spending window and soft delete wording, to keep reports and Budget consistent.
- G-5 is already closed by account deletion in 0.3.0; mark it done in the backlog.
- U-3 Add expense Save enabled before valid: settle with the designer while touching the form for recurring.
- Error codes in API responses (so the app stops telling 404s apart by wording); needed once reports add more calls.
- Real-phone checks on Android and iOS, still outstanding from the MVP.

Risks to watch:
- Time zones and "today" for recurring and alerts: define one rule (the profile's phone date offline; the group's date on the server) and test across month ends and daylight changes.
- Phone notification permission refused: the in-app list must still work.
- Server job running twice: needs the lock and an idempotent insert.

## 7. Decisions needed from the owner

| # | Question | Recommendation |
|---|----------|----------------|
| 1 | Is "Money tracking" the right theme, or should Loans/Investments (wealth) come first? | Money tracking: it raises daily use and every later module reads its data. |
| 2 | Recurring when the app was closed for weeks: create all missed items, or only the latest? | Create all, so totals stay true; show one "3 items added" notice rather than three. |
| 3 | Offline phone notifications: accept the permission prompt and a local-only alert? | Yes, asked at the first alert. |
| 4 | Do we ship push for online profiles in 0.4.0? It needs a Firebase/Apple push account and a cost cap. | No; do it in 0.5.0 with group splits, when shared groups give push a clear reason. |
| 5 | Export: CSV only for 0.4.0? | Yes. |
| 6 | Release cadence: 0.4.0 when all three modules are done, or ship each module as 0.3.x/0.4.0 as it finishes? | Ship each module when done and tested; the stores accept frequent updates and a failure stays small. |
| 7 | Server prerequisites from 0.3.0 (hosting, domain, email provider) are done before 0.4.0 starts? | Yes. Online features cannot be tested by real users until they are. |

## 8. Build status (0.4.0, 2026-12-10)

Built on branch `v_0.0.3`, using the recommendations in section 7 where the owner gave no other answer.

| Module | Built | Differences from the plan |
|--------|-------|---------------------------|
| Recurring | Phone table (schema 2) and server tables (V8), same date rule on both sides, catch-up on open, daily server job, upload on "Go online" | No "Repeats monthly" tag on Activity; rules can be added and stopped, not edited. The server uses its own calendar day. |
| Notifications | In-app budget alerts and "recurring items added", mark all read | **No phone (system) notifications yet**: they need a new native plugin and testing on real devices. Alerts are worked out in the app from the budget, so there is no server notification table. |
| Reports and export | Month view, six-month chart, categories, CSV to the share sheet | Reports and CSV are computed in the app for both profile types (no server endpoints). No week or year view. |

Not done: T-1 restore of a deleted transaction, API error codes, real-phone checks.
