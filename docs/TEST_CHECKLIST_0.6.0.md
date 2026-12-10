# Spenticals 0.6.0: what to test before the first release

Test on a real phone. Note the phone model, what you did and what you saw for anything that fails.

## Before you start (online testing only)

- The phone and the PC are on the same Wi-Fi.
- The server is running on the PC.
- The test server sends no e-mail: the app shows the confirmation code on screen.
- Push notifications are off until Firebase is set up.

## A. Offline profile (airplane mode on for the whole section)

- [ ] Create a profile with a PIN; close the app, reopen it, unlock.
- [ ] Wrong PIN five times: it makes you wait.
- [ ] Add, edit and delete an expense and an income; totals on Home and Activity match.
- [ ] Set a monthly budget; spend past 80% and past 100%: the alerts appear under Notifications.
- [ ] Add a recurring item dated today; it creates one entry, once.
- [ ] Loan with a repayment; investment; keyword rule and large-expense rule.
- [ ] Attach a receipt photo from the camera, and one from the gallery.
- [ ] Reports show the month; export CSV and open the file.
- [ ] Back up, delete the profile, restore: everything is there.
- [ ] Profile > Home layout: move and hide a section; it stays after a restart.

## B. Online profile (internet on)

- [ ] Create an online profile with your e-mail and the code; add a few entries and a budget.
- [ ] Close and reopen the app: the data is still there.
- [ ] Create a shared group, join it from a second phone, add a shared expense, mark it paid.
- [ ] Profile > Notification settings: e-mail and push show as not set up on the test server.
- [ ] Offline profile with data: "Go online"; entry count and totals match, receipts included.

## C. Offline use of an online profile

- [ ] Open the profile with internet, then turn on airplane mode, close and reopen: it unlocks and shows what you saw.
- [ ] Add an expense: it appears in Activity at once, marked as waiting. Edit it.
- [ ] Delete an older entry.
- [ ] Profile > Sync lists the waiting changes.
- [ ] Turn airplane mode off: the list empties; each change is applied exactly once.
- [ ] Try to add a loan or a budget offline: you get a clear message and nothing is half saved.
- [ ] With two phones: edit the same entry on one while the other is offline, then reconnect. The refused change is listed under Sync and can be discarded.

## D. General

- [ ] Light and dark mode; large font size in the phone settings.
- [ ] Biometric unlock.
- [ ] Delete an online account: it can no longer sign in.
