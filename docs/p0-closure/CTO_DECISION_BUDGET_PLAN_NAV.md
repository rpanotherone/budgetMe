# CTO decision: Budget plan navigation (UX-THEME-10 vs FE-042)

Decision: **Option A.** `/budget-plan` IS the Plans tab. The bottom nav stays visible on every wizard step; there is no top-left screen Back.

Why: FE-042 (approved) allows the nav only on Home, Plans, Txns, Profile, and the app already maps `/budget-plan` to Plans (`navIndexForPath` = 1, `nav_layout_test` expects the nav). No Plans overview is designed. B needs a new design (UX-THEME-14) plus route work. C splits one wizard across two chromes. A needs no new design and no app change beyond Back handling.

## Frontend Dev must implement
- Routes: keep `/budget-plan` as the tab route. Steps are page state (Details, Allocate, Review via BmStepIndicator), not new routes. Do not add `/budget-plan/new`.
- Nav: visible on all steps and states (including the editor sheet, which is a modal over the page). `navIndexForPath('/budget-plan')` stays 1.
- Back: no AppBar or top-left arrow_back. The in-page "Back" button (step 2 and 3 footer, beside Continue) goes to the previous step and keeps the entered values. On step 1 there is no Back. System back / Esc: on step 2 or 3 go to the previous step; on step 1 behave as a tab root (switch to Home tab or exit, as the other tabs do). Tapping a completed step in the indicator also goes back to that step.
- Layout: the page scrolls with bottom padding for the nav height and the footer actions (Continue stays above the nav). Check text scale 1.3 and 1.5x for overlap.
- Tests: keep the nav_layout_test expectation. Add widget tests: nav present on each step; in-page Back moves step 3 to 2 to 1 and preserves allocations; system back on step 2 returns to step 1 rather than leaving; no `arrow_back` icon button with semantics "Back" in the top row (only the footer "Back" button). Regenerate the budget-plan goldens (nav now in frame) and review them in light and dark.

## Design addendum (add to notes-ux-theme-10.md, replacing the "Non-tab screen" bullet)
> **Addendum (CTO, FE-042 reconciliation).** Budget plan is the Plans tab page, not a non-tab screen. The bottom nav (Plans active) is shown on all frames (Details, Allocate states, Review); the top-left 48 dp Back is removed and the frames' status-bar-to-content spacing is that of tab pages. Step-to-step Back is the in-page secondary "Back" button next to Continue (hidden on step 1), and the BmStepIndicator completed steps are tappable. The allocation editor sheet stays a modal over the nav. If a Plans overview page is designed later (UX-THEME-14), the wizard moves to a pushed non-tab flow with the Back control from FE-042 item 3.

The Designer should update the HTML frames only if time allows; the addendum is binding for P0 closure and the existing frames remain valid apart from the removed Back and the added nav.
