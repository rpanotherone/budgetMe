# BudgetMe UI/UX Review Tracker (CTO ↔ UI/UX Designer)

The Senior UI/UX Designer studies the product designs in `resources/` and designs pages for each new module/feature. The CTO reviews every design. Until the CTO approves, the designer works on the feedback. Only **Approved** designs go to the Senior Frontend Dev, and the Senior UI Tester verifies the build matches the approved design exactly.

Design status: Draft · In review · Changes requested · Approved · Superseded.
Each design gets an ID (`UX-<module>-<n>`), a file under `design/<module>/` (HTML/SVG mockups + notes), and a row below. Every review round is logged in the second table.

## Designs

| ID | Module | Page / component | Version | Status | Designer | Approved by / date | Implemented in (branch) | Matches design (UI Tester) |
|----|--------|------------------|---------|--------|----------|--------------------|--------------------------|----------------------------|
| UX-THEME-1 | Theme | Tokens + palette sheet (dark and light roles, contrast ratios) | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-2 | Theme | Theme toggle: Appearance row + bottom sheet (System/Light/Dark) | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-3 | Theme | Splash + onboarding | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-4 | Theme | Register / Login | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-5 | Theme | OTP page | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-6 | Theme | Forgot + Reset password | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-7 | Theme | Home | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-8 | Theme | Transactions list | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-9 | Theme | Add expense | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-10 | Theme | Budget plan | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-11 | Theme | Profile | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-12 | Theme | Edit-profile dialog | - | Draft (not started) | UI/UX Designer | - | - | - |
| UX-THEME-13 | Theme | Master page (Categories) | - | Draft (not started) | UI/UX Designer | - | - | - |

## Review rounds (CTO ↔ Designer)

| Date | Design ID | Round | Reviewer | Verdict | Feedback | Designer response / new version |
|------|-----------|-------|----------|---------|----------|---------------------------------|
| 2026-10-13 | UX-THEME-1, UX-THEME-2 | 1 | (awaiting CTO) | In review | - | Submitted v1. Files: design/theme/ux-theme-1-tokens.html, ux-theme-2-toggle.html, tokens.md, notes.md, index.html. Summary: dark=today unchanged, light has 0 AA failures over 130+ pairs, brand hexes untouched, derived amber/violet marked OWNER DECISION PENDING; toggle = Appearance row + bottom sheet. Open questions: notes.md section Questions (Q1-Q7: 5 added roles, derived shades, save-failure alert, dark findings D-1..D-6, sheet stays open, row position, wide column width) |

## Design decisions carried over (owner)

- Product name BudgetMe; INR only, ₹ sign, Indian digit grouping.
- Dark theme exists; a **light theme and a theme toggle** are in scope.
- Brand colours (#6C2EFA purple, #0F0A1E midnight, #F59E0B amber, #A78BFA lavender) change only with the owner's approval.
- Charts: a chart package (fl_chart) may be added only when wiring reports/dashboard.
- Web deep links use the hash form.
