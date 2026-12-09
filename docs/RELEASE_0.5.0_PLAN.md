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
