# Spenticals: offline and online profiles

Written 2026-12-09. **Status: built on branch `v_0.0.2` (app and server 0.3.0), released together as the first store version.** Steps 2 to 4 are done and tested; steps 1 and 5 need the owner (see section 7).

This replaces the sync design (sections 3.2 to 3.5) of `DEPLOYMENT_AND_SYNC_PLAN.md`. The cloud, security and store
sections of that document (4 and 5) still apply.

## 1. Owner decisions

1. Creating a profile asks: **Offline** or **Online**.
2. **Offline:** data stays on the phone. No email and no account.
3. **Online:** the person gives an email address, which must be **verified**. Data is saved on the server.
4. An online profile **needs internet**. It keeps no offline copy to sync later.
5. **Online gets everything.** Offline profiles get only what works on the phone.
6. An offline profile can **upgrade to online at any time**, keeping its data. This ships in the first release of
   online profiles.

## 2. What each profile gets

| Feature | Offline | Online |
|---------|---------|--------|
| Budgets, transactions, Home, categories | Yes | Yes |
| PIN and biometric unlock | Yes | Yes |
| Works without internet | Yes | No |
| Backup and restore to a file | Yes | See open point 3 |
| Use the same data on another phone, recover after losing one | Only with a backup file | Yes, sign in |
| Shared groups (create, join by code, members) | No | Yes |
| Later server features (notifications, group splits and so on) | Only if they can run on the phone | Yes |

Group split, reports, loans and the other unbuilt modules stay hidden for both until they exist.

## 3. User flows

**Create an offline profile:** name, Offline, PIN. Same as today.

**Create an online profile:** name, Online, email and password, 6-digit code from the email, PIN. The account is
created only after the code is accepted.

**Already have an account (new phone):** Online, Sign in, PIN. Data appears from the server.

**Upgrade (Profile > Go online):**
1. Enter the PIN.
2. Create an account and verify the email, or sign in to an existing one.
3. See what will be uploaded (counts of transactions, plans, categories) and confirm.
4. The app writes a local backup, then uploads.
5. The profile becomes online only after the server confirms. Any failure leaves it offline and unchanged, and the
   person can try again.

Going from online back to offline is not planned.

## 4. What has to change

### 4.1 App
- The storage choice moves from build time (`DATA_SOURCE`, `dataSourceProvider`) to the **unlocked profile**. Both sets
  of repositories already exist.
- Profile registry (schema version 2): add profile type and account email. Existing profiles become **offline**.
- Login tokens stored per profile in secure storage.
- Router: the profile picker is the entry point for both types.
- Create-profile choice screen, email and code screens (reuse register and OTP), "Go online" flow.
- Hide features by profile type. This is separate from `showUnfinishedControls`, which hides unbuilt features.
- Online profile without internet: a clear "No connection" state with Retry. Nothing is queued.
- Web build: online profiles only.

### 4.2 Backend
- **Enforce email verification.** Today `register` creates an active account and returns tokens without checking the
  email. It must require the proof returned by `/auth/otp/verify`.
- **Import endpoint** for the upgrade: takes the profile's categories, category settings, plans, allocations and
  transactions into the account's personal group. One database transaction (all or nothing), safe to repeat (an upload
  id prevents duplicates), size limited. It must accept valid history that the normal API would refuse to create today,
  such as an old expense in a category that has since been archived.
- **Account and data deletion.** There is no endpoint for it today, and both stores require it in the app.

### 4.3 Operations and legal
Online profiles cannot be released until the server is deployed: hosting, domain with HTTPS, email sending, backups and
monitoring. The privacy policy now says there is no online account, so it and the store data forms must be updated
before the online release.

## 5. Order of work

Sizes: S about 1-2 days of agent work, M about 3-5, excluding owner review.

| Step | Work | Size | Done when |
|------|------|------|-----------|
| 1 | Server deployment (staging, then production) and email sending | M | A real code arrives by email and a test phone signs in over HTTPS |
| 2 | Backend: verified registration, account deletion | S | Registration without a verified email is refused; deletion removes the account's data |
| 3 | App: profile type, choice screen, online sign-up and sign-in, feature hiding | M | Both profile types work side by side on one phone |
| 4 | Upgrade: import endpoint and "Go online" flow | M | Totals match before and after; an interrupted upload loses and duplicates nothing |
| 5 | Privacy policy, store forms, tests on real phones | S | Release checklist passes |

Steps 2 and 3 can start while step 1 is in progress. Online profiles are released only when steps 1 to 5 are done.

## 6. Open points for the owner

| # | Question | Recommendation |
|---|----------|----------------|
| 1 | Release the offline app to the stores first and add online as an update? | Yes. The offline release does not wait for a server. |
| 2 | Upgrading into an account that **already has data** (for example a second offline phone): what happens on a clash? | Merge: add all transactions, match categories by name, keep the account's plan when both have one for a month, and show this before confirming. |
| 3 | "Online gets everything": does that include file backup? Their data is on the server, so it would be a new export built from server data. | Leave it to the export module. |
| 4 | Do online profiles also use a PIN on the phone? | Yes, as a device lock. |
| 5 | How long to keep the old phone data after an upgrade? | 30 days, then delete. |
| 6 | Hosting, domain, email provider and monthly cap, Apple and Google accounts | See sections 4 and 5 of `DEPLOYMENT_AND_SYNC_PLAN.md`. |

## 7. Build status (2026-12-10)

Steps 2, 3 and 4 are built. Tests: Flutter 2050 passing; backend 941 passing (`ProfileModesE2ETest` covers verified registration, import, re-import, merge, deletion and shared groups).

| Area | What exists |
|------|-------------|
| Backend | Registration needs the emailed code (`requireEmailProof`, setting `verified-email`). `DELETE /users/me` (password required, 409 when sole admin of a shared group; data purged, user row anonymized, email freed). `POST /users/me/import` (idempotent: ids derived from user id and phone id; categories matched by name; account plan wins; transactions upserted). A token of a deleted account now gets 401. |
| App | Choice screen at profile creation (offline or online); online sign-up with email code; per-profile sessions in secure storage; online unlock checks the server ("No connection" or "Sign in again"); "Go online" upgrade for offline profiles (upload once, phone copy kept 30 days); account deletion in Account & security; unfinished features hidden for offline profiles. |
| Legal | Privacy policy rewritten for both modes (app, `docs/legal/privacy-policy.html`, `docs/legal/PRIVACY_POLICY.md`; the last two are generated from the app text). |
| Build | `build-apps.yml` passes `API_BASE_URL` (repository variable). Release Android manifest has INTERNET. |

Decisions taken for the open points in section 6: 1 no separate offline release (one release with both modes); 2 merge as recommended; 3 not in this release; 4 yes, PIN is a device lock; 5 30 days.

Still to do by the owner before release: step 1 (server, domain, HTTPS, email provider), step 5 (store forms, real-phone tests), set `API_BASE_URL`, own `support@spenticals.com`.
