# Spenticals UI/UX Review Tracker (CTO ↔ UI/UX Designer)

The Senior UI/UX Designer studies the product designs in `resources/` and designs pages for each new module/feature. The CTO reviews every design. Until the CTO approves, the designer works on the feedback. Only **Approved** designs go to the Senior Frontend Dev, and the Senior UI Tester verifies the build matches the approved design exactly.

Design status: Draft · In review · Changes requested · Approved · Superseded.
Each design gets an ID (`UX-<module>-<n>`), a file under `design/<module>/` (HTML/SVG mockups + notes), and a row below. Every review round is logged in the second table.

## Designs

| ID | Module | Page / component | Version | Status | Designer | Approved by / date | Implemented in (branch) | Matches design (UI Tester) |
|----|--------|------------------|---------|--------|----------|--------------------|--------------------------|----------------------------|
| UX-THEME-1 | P0 theme | Token table and palette sheet (dark + light roles, contrast) | v1.2 (v1 2026-10-13, v1.1 + D-8/D-9/chartBlue/glyph rule 2026-10-29) | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-2 | P0 theme | Theme toggle (Appearance row + sheet) | v1 (+ v1.1 note) | Approved (CTO 2026-10-13) | UI/UX Designer | CTO, 2026-10-13 | - | - |
| UX-THEME-3 | P0 theme | Splash + onboarding | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-4 | P0 theme | Register / Login | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-5 | P0 theme | OTP page (with resend countdown) | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-6 | P0 theme | Forgot / Reset password | v1 (+ success copy) | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-7 | P0 theme | Home | v1.1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-8 | P0 theme | Transactions list | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-9 | P0 theme | Add expense | v1.1 (Description optional) | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-10 | P0 theme | Budget plan | v1.1 (thresholds 75/80/90) | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-11 | P0 theme | Profile | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-12 | P0 theme | Edit-profile dialog | v1 (+ phone copy) | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |
| UX-THEME-13 | P0 theme | Master page (Categories) | v1 | Approved (CTO 2026-10-29) | UI/UX Designer | CTO, 2026-10-29 | - | - |

Brief for UX-THEME-1..13: `docs/p0-closure/THEME_DESIGNER_BRIEF.md`; deliverables under `design/theme/`.

## Review rounds (CTO ↔ Designer)

| Date | Design ID | Round | Reviewer | Verdict | Feedback | Designer response / new version |
|------|-----------|-------|----------|---------|----------|---------------------------------|
| 2026-10-13 | UX-THEME-1, UX-THEME-2 | 1 | CTO | APPROVED (v1) | v1.1 requested: dark a11y column (D-1..D-5), D-7, toggle announce / arrow-key notes. Answers to 7 questions. Review: docs/p0-closure/reviews/UX-THEME-round1.md | v1.1 delivered (round 2) |
| 2026-10-29 | UX-THEME-1 v1.1, UX-THEME-4, UX-THEME-7 | 2 | CTO | APPROVED (no changes) | D-5 at 58 %, D-7 (textPrimary label), amber lockout banner, 560 px column, Home empty copy. UX-THEME-round2.md | Recorded |
| 2026-10-29 | UX-THEME-11, 12, 5, 6, 7 v1.1, FE-042 note | 3+4 | CTO | APPROVED (12 with a copy change) | D-8 applied (thumb = background, recorded as tokens v1.2); phone copy "Enter a valid phone number, for example +919876543210."; BmOtpBoxes approved; reset success copy "You've been signed out on your other devices."; Continue disabled accepted. UX-THEME-round3-4.md | Copy applied in mockups; tokens v1.2 |
| 2026-10-29 | UX-THEME-3, 8, 9, 10, 13 | 5 | CTO | APPROVED (9 and 10 with one change each) | UX-THEME-9: Description optional; UX-THEME-10: alert thresholds 75/80/90, default 80; glyph tone rule, chartBlue, D-9 approved; category colours = palette key (module 2). UX-THEME-round5.md | v1.1 of 9 and 10 applied; tokens v1.2 table; all rows Approved |

## Design decisions carried over (owner)

- Product name Spenticals; INR only, ₹ sign, Indian digit grouping.
- Dark theme exists; a **light theme and a theme toggle** are in scope.
- Brand colours (#6C2EFA purple, #0F0A1E midnight, #F59E0B amber, #A78BFA lavender) change only with the owner's approval.
- Charts: a chart package (fl_chart) may be added only when wiring reports/dashboard.
- Web deep links use the hash form.

## UI redesign v2 (24 screens)

| ID | Scope | Version | Status | Owner | Notes |
|----|-------|---------|--------|-------|-------|
| UX-V2-1 | Full-app redesign, mockups in `design/v2/` and the Design canvas | v2 | Built on `feature/ui-redesign-v2`, tested (Round 5 PASS), awaiting owner review | UI/UX Designer | Not approved or merged. Gaps and open decisions are listed in PROGRESS_TRACKER.md (UI redesign v2). |
