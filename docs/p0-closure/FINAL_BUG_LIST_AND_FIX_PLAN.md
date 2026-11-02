# P0 closure: final bug list and fix plan (owner-approved split, 2026-10-31)

Base for all frontend fixes: `feature/ui-functionality` @ 50b5c42 (521 Flutter tests green). Backend is merged and signed off (v_0.0.1). Bug details: `test/ui` branch `BUG_TRACKER.md` rows FE-061..075 and `docs/UI_DESIGN_CONFORMANCE.md`; designs: `design/theme/` (approved UX-THEME-1..13).

## Final open list

| ID | Sev | Item | Fix owner |
|----|-----|------|-----------|
| FE-065 | High | Appearance choice not saved on the web release build; "Couldn't save your choice" on every selection | Dev A |
| FE-066 | Medium | Appearance sheet keeps dark container when switching to Light | Dev A |
| FE-068 | Low | Appearance sheet layout vs UX-THEME-2 (drag handle; preview left, check circle right) | Dev A |
| FE-061 | Medium | Notifications and Sync status pages have no visible back control | Dev B |
| FE-062 | Low | Touch targets: Sync "Keep mine"/"Use server" 23-27 px, "Save Category" 41 px | Dev B |
| FE-070 | Low | Home scroll region not keyboard-focusable | Dev B |
| FE-063 | Medium | OTP input has no accessible name and no autocomplete=one-time-code | Dev C |
| FE-072 | Low | OTP page structure/copy vs UX-THEME-5 (logo+shield header, label, neutral success line) | Dev C |
| FE-073 | Low | Back control: filled circle instead of plain 48 px arrow (OTP/Forgot) | Dev C |
| FE-064 | Low | Lockout countdown starts at 15:00 instead of from Retry-After (mm:ss) | Dev D |
| FE-067 | Low | Lockout banner: title + body per UX-THEME-4 | Dev D |
| FE-071 | Low | Wrong-credentials copy "Invalid email, phone or password." | Dev D |
| FE-069 | Low | Phone error truncated at 390 px; must wrap | Dev D |
| FE-074 | Low | Edit-profile dialog: filled inset-label fields + focus ring; phone shown as "+91 98765 43210" | Dev E |
| FE-075 | Low | Profile copy "Notifications"; biometric icon shield-check | Dev E |
| GLYPH | Low | Glyph-tone helper on ALL remaining pages with tinted tiles | Dev E |
| UX-10 | Design | Budget plan: alert-threshold editor (75/80/90, default 80), allocation editor sheet, Review step, unallocated banner (mock numbers) | Dev F |
| UX-13 | Design | Categories master page: add-category form w/ validation, hover rows, palette-key swatches | Dev G |
| DOC | Info | FE-053 and FE-060 accepted/documented in FRONTEND_ARCHITECTURE.md | Dev G |

## Accepted / deferred (no work now)
FE-060, FE-053 accept-document (Dev G writes the note); FE-059 accepted; FE-058, FE-017, BE-031, INT-005, FE-027, FE-028 deferred with sign-off; backend items all merged and verified.

## Process
1. Seven Developers, each in own worktree/branch cut from 50b5c42 (`fix/p0-a` .. `fix/p0-g`), 20-25 minute time-box, commit after every item, small output.
2. Integration: merge `fix/p0-*` into `integrate/p0-frontend`, resolve conflicts, `flutter analyze` + `flutter test`.
3. UI Tester merges `test/ui` + integration branch, un-skips fixed-bug tests, runs conformance + e2e-ui once, reports per-ID verdicts.
4. Merge into `v_0.0.1`, final full verification (backend suite, Flutter suite, e2e), tag `p0-closure-complete`. Items unfinished at the time-box are logged as P0.5, never merged half-built.
