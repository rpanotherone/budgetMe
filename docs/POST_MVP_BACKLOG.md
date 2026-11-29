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

## Categories (raised in P1 Categories backend review)
| # | Item | Current MVP behaviour | Later |
|---|------|-----------------------|-------|
| C-1 | Custom colours | Any valid `#RRGGBB` is accepted; the approved palette is only used by the seed | Restrict to the approved palette if design wants it |
| C-2 | Cross-group delete rule | Hard delete is only possible inside a category's own group | Revisit if categories become shareable between groups |
| C-3 | Performance | A group's categories are loaded with two queries and filtered in memory | Revisit if a group ever has thousands of categories |
| C-4 | Exotic-character name matching | Service check (Java lower-case) runs first, DB index is a backstop | Align Java and Postgres case rules for unusual scripts |
| C-5 | Shared icons | Seed uses the closest of the 18 offered icons, so some categories share one | Add dedicated icons for Insurance, Personal care, Refunds, Other, etc. (done in the frontend step where possible) |

## Plans and Budgets (raised in modules 3-4 backend review)
| # | Item | Current MVP behaviour | Later |
|---|------|-----------------------|-------|
| B-1 | Amount caps | Plan total max 10 crore, one allocation max 1 crore | Revisit if real users need more |
| B-2 | Spending window | Spent counts EXPENSE rows with the plan id AND a date inside the plan month | Decide whether rows outside the month but carrying the plan id should count |
| B-3 | Copy previous month with no previous plan | Returns 404 on POST | Consider 409 or a clearer error |
| B-4 | Plan-level status threshold | Fixed 80 against the total | Per-plan setting |
| B-5 | Default plan name | Server builds e.g. "November 2026 budget" when none is sent | Keep or move to the client |
| B-6 | Query plan | Index use reasoned from the schema, no EXPLAIN run | Check with EXPLAIN on real data volumes |
| B-7 | Soft-delete of transactions | transactions has no delete marker, so none is excluded | Transactions module (5) must add the predicate to PlanSpendRepository.spentByCategory if it adds one |

## Transactions (module 5)
- T-1: Restore endpoint for soft-deleted transactions.
- T-2: Decide whether an editor demoted to viewer should keep edit rights on their own rows (currently loses them, role check first).
- T-3: "Verified" tag, Receipt and Recurring indicators on Activity have no backing data until modules 10 and 8.
- T-4: Measure list/summary performance on a large table (EXPLAIN); indexes exist but untested at scale.
