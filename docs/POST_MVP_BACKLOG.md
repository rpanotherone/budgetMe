# Post-MVP backlog (next release)

Decided 2026-11-28: the team is focused on the MVP. Items here are good ideas that are intentionally NOT in the MVP. Add new ones at the bottom of the right section.

## Groups (raised in P1 Step 1 review)
| # | Item | Current MVP behaviour | Later |
|---|------|-----------------------|-------|
| G-1 | Limits per user and per group | No cap on groups per user or members per group | Add configurable caps (and a plan-based limit via `plan_type`) |
| G-2 | Rename a PERSONAL group | Allowed | Decide whether to lock the name or keep it editable |
| G-3 | Joining a group twice | Idempotent: 201 first time, 200 afterwards, role unchanged | Revisit whether a 409 is better for clients |
| G-4 | Rejoin after leave/removal | Allowed straight away with the current code (rotating the code blocks them) | Optional block list or "removed users cannot rejoin until invited" |
| G-5 | Account deletion | Not built; the FK blocks deleting a user who owns a personal group | Delete-account flow must archive/transfer the user's groups first |
| G-6 | Other invite channels | Shareable code only | Email / phone invites (service is built so they can be added without a rewrite) |
| G-7 | Join rate limit on live Redis | Tested against the in-memory store only | Add an integration test against real Redis 7.4 |
| G-8 | Registration-transaction failure test | Covered by a unit test only | Add an integration test that forces a failure inside the real transaction |

## Frontend / UI redesign v2 (from the 2026-11 test rounds)
| # | Item | Notes |
|---|------|-------|
| U-1 | Text hierarchy after the contrast change | Secondary and tertiary text colours are now close together; needs a design review |
| U-2 | Group-split segmented control is 44 px | Android guideline is 48 px |
| U-3 | Add expense Save is enabled before the form is valid | Confirm the intended behaviour |
| U-4 | Mockup gaps | Login Sign in / Create account control, Onboarding envelope illustration, OTP masked-number line, Forgot password single view with Confirm field, Add expense payment-method field, Reports Week/Month/Year control, Categories seed list, Profile counts and stats |
| U-5 | Mock data consistency | e.g. Transport shows ₹4,800 of ₹10,000 on Home but ₹8,900 of ₹8,500 on Budget; goes away when real data is wired |
