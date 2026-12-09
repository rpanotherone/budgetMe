# Spenticals 0.5.0: the remaining modules

Written 2026-12-10. Owner instruction: after 0.4.0, build the rest in the next version, **without AI insights (module 15)
and without SMS/WhatsApp OTP**. Module numbers match `PROGRESS_TRACKER.md`.

Same rule as before: every feature works on offline profiles (data on the phone) and online profiles (data on the
server), unless it cannot, and "Go online" carries the new data with it.

## Order of work

| Order | Module | Offline | Online | Size | Notes |
|-------|--------|---------|--------|------|-------|
| 1 | 11 Loans (borrowed and lent, repayments, EMI) | Yes | Yes | M | A repayment can be recorded as a transaction; EMI can use a recurring rule |
| 2 | 12 Investments (holdings, amount invested, current value) | Yes | Yes | M | Values are typed in by the person; **no market price feed** |
| 3 | 14 Rules (note contains X -> category; large spend alert) | Yes | Yes | M | Applied when adding an entry; alerts use the 0.4.0 notifications |
| 4 | 8b Group splits and settle up | No (needs shared groups) | Yes | L | Equal, exact and percentage splits; who owes whom |
| 5 | 10 Receipts (photo attached to an entry) | Yes | Yes | M | No text reading from the photo (that would be AI/OCR). Needs a camera/file plugin and a server file store |
| 6 | 16 Extras: custom icons and home layout | Yes | Yes | S | SMS/WhatsApp OTP excluded |
| 7 | 17 Production readiness: load check, retention of audit rows, error reporting hook | - | Yes | M | |

Each module: server and phone data, screens, upload on "Go online", account deletion, tests, one commit. Screens stay
hidden in release builds until their module is real.

## Needs something from the owner
- **Receipts:** where the server keeps files (its own disk for a first release, or object storage with a cost).
- **Push and email notifications** (left from 0.4.0): a Firebase and Apple push account. Not in this release unless provided.
- **Production readiness:** the server must exist first (hosting, domain).

## Not in this release
AI insights (15), SMS and WhatsApp OTP, market price feeds, reading text from receipts, bank import.

## Build status (0.5.0, 2026-12-10)

Built on branch `v_0.0.4`. Not pushed or tagged. Server suite: 968 tests, 0 failures (the opt-in load check is
skipped). App: 2057 tests passed, 10 skipped; `flutter analyze` shows 4 old deprecation notes.

| Module | Built | Differences from the plan |
|--------|-------|---------------------------|
| 11 Loans | Borrowed and lent, repayments, EMI field; phone and server (V9); upload on "Go online" | Loans can be added and deleted, not edited. A repayment is not recorded as a transaction, and EMI does not create a recurring item. |
| 12 Investments | Holdings with a value typed by hand; phone and server (V10) | No price feed, as planned. |
| 14 Rules | A word in the note picks the category on Add expense; large-spend notice in Notifications; phone and server (V11) | Rules are added and removed, with no on/off switch or editing. |
| 8b Group splits | Equal, exact and percentage splits, balances, suggested payments, "mark as paid"; server (V12) | Online only. A split is its own record: it does not create a transaction. No editing (delete and add again). |
| 10 Receipts | One photo per entry from camera or gallery; phone and server (V13) | Photos only (no PDF), at most 2 MB, **stored in the database** so no file server is needed yet. No text reading. |
| 16 Extras | Home layout: move or hide sections | Category icons and colours already had their screen. Layout is kept per phone, not synced. No SMS/WhatsApp OTP. |
| 17 Production readiness | Audit rows deleted after 12 months (`spenticals.audit.retention-days`), app error hook, load check | No crash tracker is connected; the server and app hooks only log. |

Load check (local machine, one account with 20,000 transactions, 20 callers at once, 95th percentile): dashboard
192 ms, transaction list 63 ms, search 115 ms, summary 18 ms. It is not a test of real hosting.

Still to do before release: try the camera and gallery on a real Android phone and iPhone (the plugin was only tested
with a stand-in), try an upgrade from 0.3.0 data to this build on a phone, and the server hosting steps from 0.3.0.
