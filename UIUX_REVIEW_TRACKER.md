# BudgetMe UI/UX Review Tracker (CTO ↔ UI/UX Designer)

The Senior UI/UX Designer studies the product designs in `resources/` and designs pages for each new module/feature. The CTO reviews every design. Until the CTO approves, the designer works on the feedback. Only **Approved** designs go to the Senior Frontend Dev, and the Senior UI Tester verifies the build matches the approved design exactly.

Design status: Draft · In review · Changes requested · Approved · Superseded.
Each design gets an ID (`UX-<module>-<n>`), a file under `design/<module>/` (HTML/SVG mockups + notes), and a row below. Every review round is logged in the second table.

## Designs

| ID | Module | Page / component | Version | Status | Designer | Approved by / date | Implemented in (branch) | Matches design (UI Tester) |
|----|--------|------------------|---------|--------|----------|--------------------|--------------------------|----------------------------|
| UX-THEME-1 | P0 theme | Token table and palette sheet (dark + light roles, contrast) | v1.1 | Approved (2026-10-29) | UI/UX Designer | - | - | - |
| UX-THEME-2 | P0 theme | Theme toggle (Appearance row + sheet) | v1 (Approved) / v1.1 note | v1 Approved; v1.1 note In review | UI/UX Designer | - | - | - |
| UX-THEME-3 | P0 theme | Splash + onboarding | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-4 | P0 theme | Register / Login | v1 | Approved (2026-10-29) | UI/UX Designer | - | - | - |
| UX-THEME-5 | P0 theme | OTP page (with resend countdown) | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-6 | P0 theme | Forgot / Reset password | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-7 | P0 theme | Home | v1.1 | v1 Approved; v1.1 In review | UI/UX Designer | - | - | - |
| UX-THEME-8 | P0 theme | Transactions list | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-9 | P0 theme | Add expense | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-10 | P0 theme | Budget plan | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-11 | P0 theme | Profile | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-12 | P0 theme | Edit-profile dialog | v1 | In review | UI/UX Designer | - | - | - |
| UX-THEME-13 | P0 theme | Master page (Categories) | v1 | In review | UI/UX Designer | - | - | - |

Brief for UX-THEME-1..13: `docs/p0-closure/THEME_DESIGNER_BRIEF.md`; deliverables under `design/theme/`.

## Review rounds (CTO ↔ Designer)

| Date | Design ID | Round | Reviewer | Verdict | Feedback | Designer response / new version |
|------|-----------|-------|----------|---------|----------|---------------------------------|
| 2026-10-13 | UX-THEME-1, UX-THEME-2 | 1 | CTO | v1 Approved (both). v1.1 requested | See docs/p0-closure/reviews/UX-THEME-round1.md | Submitted v1. Files: design/theme/ux-theme-1-tokens.html, ux-theme-2-toggle.html, tokens.md, notes.md, index.html. Summary: dark=today unchanged, light has 0 AA failures over 106 pairs, brand hexes untouched, derived amber/violet marked OWNER DECISION PENDING; toggle = Appearance row + bottom sheet. Open questions: notes.md section Questions (Q1-Q7: 5 added roles, derived shades, save-failure alert, dark findings D-1..D-6, sheet stays open, row position, wide column width) |
| 2026-10-29 | UX-THEME-1 v1.1, UX-THEME-4, UX-THEME-7 | 2 | (CTO, see next row) | In review | - | Submitted: v1.1 dark a11y column + D-7 proposal (D-5 at 58 % not 55 %, see tokens.md); UX-THEME-4 (lockout, offline, inline errors); UX-THEME-7 (Home, 1200 px column). Files in design/theme/. Questions: notes-ux-theme-4.md, notes-ux-theme-7.md |
| 2026-10-29 | UX-THEME-1 v1.1, UX-THEME-4, UX-THEME-7 | 2 | CTO | APPROVED (no changes) | D-5 at 58 % approved; D-7 approved; amber lockout banner OK; auth fields use full 560 px column; Home empty-state copy approved | Recorded; see docs/p0-closure/reviews/UX-THEME-round2.md |
| 2026-10-29 | UX-THEME-11, 12, 5, 6 | 3 | (awaiting CTO) | In review | - | Batch 2 submitted: ux-theme-11-profile, 12-edit-profile, 5-otp, 6-forgot (.html + notes-ux-theme-N.md). Open questions in each notes file; new dark finding D-8 (switch thumb 2.54:1, proposal thumb=background) |
| 2026-10-29 | UX-THEME-7 v1.1, FE-042 note | 4 | (awaiting CTO) | In review | - | Home header scrolls above 1.3x, stat cards stack at 1.5x+, frames 1.5x/2.0x; bell->Notifications, Profile Sync status row, back/close affordance and 4-tab nav: design/theme/notes-fe-042-navigation.md; Profile mock (UX-THEME-11) updated with the Sync status row |
| 2026-10-29 | UX-THEME-3, 8, 9, 10, 13 | 5 | (awaiting CTO) | In review | - | Batch 3 submitted: ux-theme-3-onboarding, 8-transactions, 9-add-expense, 10-budget-plan, 13-master-categories (+ notes-ux-theme-N.md). New: glyph tone rule (light *Text roles on tinted tiles), proposed role chartBlue, dark findings D-8 (switch thumb) and D-9 (onboarding dot). Forgot/Reset success sentence confirmed by BE-014. |

## Design decisions carried over (owner)

- Product name BudgetMe; INR only, ₹ sign, Indian digit grouping.
- Dark theme exists; a **light theme and a theme toggle** are in scope.
- Brand colours (#6C2EFA purple, #0F0A1E midnight, #F59E0B amber, #A78BFA lavender) change only with the owner's approval.
- Charts: a chart package (fl_chart) may be added only when wiring reports/dashboard.
- Web deep links use the hash form.
