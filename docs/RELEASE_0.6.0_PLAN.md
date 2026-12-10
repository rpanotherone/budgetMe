# Spenticals 0.6.0: notifications and offline use for online profiles

Written 2026-12-10. Owner instruction: build push and e-mail notifications, and offline sync for people who chose an
online profile. Offline profiles are unchanged: their data stays on the phone.

## What is built

**Notifications (online profiles).** Budget near or over its limit, large expense, recurring entry added, shared
expense or payment added by someone else. The server checks every 15 minutes and sends each alert once per channel.
Push is on by default once the phone allows it; e-mail is off until switched on, and needs a verified address.
Profile > Notification settings.

**Offline sync (online profiles).** The server stays the source of truth.

| Without a connection | Works? |
|----------------------|--------|
| Open the profile (opened online at least once) | Yes |
| See screens opened before | Yes, as last seen |
| Add, change, delete transactions | Yes, queued and sent later |
| Budget, Home and report totals include queued entries | No, after sync (the Activity list does) |
| Budgets, categories, loans, rules, splits, receipts, recurring | Read only |

Profile > Sync shows what is waiting and what the server refused. A queued create carries an `Idempotency-Key`, so
resending cannot duplicate it. A change to an entry someone else edited meanwhile is refused and shown, not merged.

## What the owner has to set up

**E-mail:** the mail service already used for sign-in codes (`EMAIL_PROVIDER=selfhosted`, `EMAIL_SERVICE_URL`,
`EMAIL_SERVICE_API_KEY`). Nothing new.

**Push:** a Firebase project (free).
- Server: `PUSH_PROVIDER=fcm`, `FIREBASE_CREDENTIALS_PATH` (service account file; never commit it).
- App build: `FIREBASE_API_KEY`, `FIREBASE_PROJECT_ID`, `FIREBASE_SENDER_ID`, `FIREBASE_ANDROID_APP_ID`,
  `FIREBASE_IOS_APP_ID` as repository variables for `build-apps.yml`. Without them the app works with push off.
- iPhone also needs a paid Apple developer account: an APNs key added in Firebase, the Push Notifications capability,
  and a signed build. The current unsigned `.ipa` cannot receive push.

## Notes
- Minimum iOS is now 15 (needed by the Firebase libraries).
- Saved answers and the queue are kept unencrypted in the app's private storage, and removed with the profile.
- The privacy policy has to mention Firebase (device token, alert text) before push is switched on.
- Server migration V14.

The AI model research is in [AI_MODEL_RESEARCH.md](AI_MODEL_RESEARCH.md); nothing of it is built.
