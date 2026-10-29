# BudgetMe UI/UX Review Tracker (CTO ↔ UI/UX Designer)

The Senior UI/UX Designer studies the product designs in `resources/` and designs pages for each new module/feature. The CTO reviews every design. Until the CTO approves, the designer works on the feedback. Only **Approved** designs go to the Senior Frontend Dev, and the Senior UI Tester verifies the build matches the approved design exactly.

Design status: Draft · In review · Changes requested · Approved · Superseded.
Each design gets an ID (`UX-<module>-<n>`), a file under `design/<module>/` (HTML/SVG mockups + notes), and a row below. Every review round is logged in the second table.

## Designs

| ID | Module | Page / component | Version | Status | Designer | Approved by / date | Implemented in (branch) | Matches design (UI Tester) |
|----|--------|------------------|---------|--------|----------|--------------------|--------------------------|----------------------------|
| UX-THEME-1 | P0 theme | Token table and palette sheet (dark + light roles, contrast) | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-2 | P0 theme | Theme toggle (Appearance row + sheet) | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-3 | P0 theme | Splash + onboarding | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-4 | P0 theme | Register / Login | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-5 | P0 theme | OTP page (with resend countdown) | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-6 | P0 theme | Forgot / Reset password | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-7 | P0 theme | Home | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-8 | P0 theme | Transactions list | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-9 | P0 theme | Add expense | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-10 | P0 theme | Budget plan | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-11 | P0 theme | Profile | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-12 | P0 theme | Edit-profile dialog | - | Draft (Not started) | Designer | - | - | - |
| UX-THEME-13 | P0 theme | Master page (Categories) | - | Draft (Not started) | Designer | - | - | - |

Brief for UX-THEME-1..13: `docs/p0-closure/THEME_DESIGNER_BRIEF.md`; deliverables under `design/theme/`.

## Review rounds (CTO ↔ Designer)

| Date | Design ID | Round | Reviewer | Verdict | Feedback | Designer response / new version |
|------|-----------|-------|----------|---------|----------|---------------------------------|
| _none yet_ | | | | | | |

## Design decisions carried over (owner)

- Product name BudgetMe; INR only, ₹ sign, Indian digit grouping.
- Dark theme exists; a **light theme and a theme toggle** are in scope.
- Brand colours (#6C2EFA purple, #0F0A1E midnight, #F59E0B amber, #A78BFA lavender) change only with the owner's approval.
- Charts: a chart package (fl_chart) may be added only when wiring reports/dashboard.
- Web deep links use the hash form.
