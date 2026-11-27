# UI Test Report: redesign v2 (commit 730560e, feature/ui-redesign-v2)

Worktree: D:\allData\projects\BudjetMe-ui-test (detached). No app code was edited.

## Automated results
- `flutter pub get`: OK. (It regenerated the desktop plugin registrant files; I reverted them.)
- `flutter analyze`: 4 issues, all `info`, all deprecated_member_use in test/features/auth/field_semantics_nodes_test.dart. Nothing in lib/.
- `flutter test`: **638 passed, 1 skipped, 0 failed**. This matches the developer's claim.
- `flutter build web`: **builds** (`build\web`, compile 51 s).
- Scratch tests are in `ui_test_v2/` (not committed):
  - `zz_scratch_v2_stress_test.dart` covers 7 pages (5 new + Home + Profile) × 5 sizes (320x568 @1.0/1.3/2.0, 360x740 @2.0, landscape 844x390) × light/dark, plus Flutter a11y guidelines. Result: **70/70 overflow cases pass**; 4/7 guideline runs pass and 3 fail (findings below).
  - `zz_scratch_receipt_pop_test.dart`: 1 test, fails (bug 2 below).
- Browser preview: not tried. Login needs a backend, so I relied on widget tests.

## Per-screen verdict vs design/v2 mockups
| Screen | Copy/order | Colours (`context.bm`, no raw) | Overflow 320 / x2.0 / light+dark | Entry point | Verdict |
|---|---|---|---|---|---|
| Bottom nav (Home·Activity·+·Budget·Profile) | matches | OK | OK | n/a | PASS |
| /recurring | matches (all mockup strings present, ₹ via formatInr) | OK | OK | Profile → Money | PASS |
| /rules | matches | OK | OK | Profile → Tools | PASS |
| /insights | matches | OK | OK | Home AI insight, Profile | PASS |
| /group-split | matches | OK | OK | Groups → "Split an expense" | PASS (Low notes) |
| /receipt | matches | OK | OK | **none** | **FAIL** (bugs 1, 2) |

No `Color(0x…)` or `Colors.*` appears in any changed lib file. Indian ₹ grouping goes through `formatInr` everywhere.

## Bugs
1. **High: /receipt is unreachable.** router.dart:275 registers it, but nothing in lib pushes `/receipt`. Add Expense, where the receipt drop area should live, has no link to it.
   Repro: search for `'/receipt'` in lib. Expected: an entry point, e.g. a receipt or scan action on Add Expense. Actual: only a deep link reaches it.
2. **High: "Use details" crashes on a deep link.** frontend/lib/features/receipts/presentation/pages/receipt_page.dart:105 calls `context.pop()` with no guard.
   Repro: open /receipt directly (empty stack) and tap "Use details". Actual: `GoError: There is nothing to pop`. Expected: fall back like BmPage (bm_page.dart:139-142, canPop ? pop : go('/home')). Proven by zz_scratch_receipt_pop_test.dart.
3. **Low: group split with 0 people selected** (group_split_page.dart:96-99). Untick every member. Actual: shows "0 of 5 people · ₹0 each · balanced" in success green. Expected: a warning state such as "Select at least one person". The Save button is correctly disabled.
4. **Low: "balanced" is always claimed** (group_split_page.dart:87,98). Shares are rounded, so with amounts that don't divide evenly the shares won't sum to the total. The mock amount (₹3,600) hides this.
5. **Low (info): segmented control targets are 44 px high** (bm_choice.dart:41, "Equally / By amount / By %"). This meets the project's 44 px rule but fails Android's 48 px guideline. Decide which standard applies.
6. **Low: text contrast below WCAG AA on Home and Profile (dark theme, 12 px text).** Ratios: 3.53 and 2.77 on Home; 3.92 ×2 on Profile. Likely tertiary or caption roles. The changed rows on these pages may be the cause, but this was not isolated.

## Other checks
- Back navigation: every new page uses `BmPageHeader(showBack: true)` / BmPage, which pops or falls back to /home. The existing tests confirm push and canPop for Groups→split and Home→Insights.
- Semantics: member rows, switches and nav items have labels, and icon-only buttons are labelled (labeledTapTargetGuideline passes on all 5 new screens).
- Not done: pixel comparison to the mockups, or a manual browser run.

---

# Round 2 (commit 66e9c02)

## Automated results
- `flutter analyze`: 4 issues, all `info`. They are the same deprecated-API warnings in test/ as Round 1.
- `flutter test`: **644 passed, 1 skipped, 0 failed**.
- `flutter build web`: builds.
- Scratch stress/a11y test: now also covers /transactions and /add-expense (9 pages; `ui_test_v2/zz_scratch_v2_stress_test.dart`). Result: **95 passed, 5 failed**:
  - 2 overflow failures on /transactions at 320x568 @2.0 (new, bug R2-1);
  - 3 a11y guideline failures: /group-split 44 px tap targets (known), /home contrast, /transactions contrast.
- Receipt deep-link pop test: **passes**.

## Fix verification
| Round 1 bug | Status |
|---|---|
| 1. /receipt unreachable | **Fixed**: add_expense_page.dart:362 pushes `/receipt` |
| 2. "Use details" pop crash | **Fixed**: the scratch test passes with an empty stack |
| 3. Split with 0 people | **Fixed**: amber "Select at least one person to split with" |
| 4. Split rounding | **Partly fixed**: see R2-2 |
| 6. Dark contrast | **Partly fixed**: Profile now passes; Home still has one 12 px text at 3.38:1 (was 3.53 and 2.77); Transactions has two at 3.92:1 |
| 5. 44 px segmented control | Unchanged; it was a policy question |

## New changes
- Home hero card and quick actions: no overflow at 320 / @1.3 / @2.0 / landscape, light or dark. PASS, apart from the contrast note.
- Activity Spent/Received strip and day-net headers: copy matches the design ("Activity", "Spent", "Received", "TODAY · −₹…"). FAIL at 320 @2.0 (R2-1).
- Loans mock repository (loans_repository.dart): covered by existing tests (v2_pages, master_back, a11y baseline), all green. Not stress-tested.

## New bugs
- **R2-1 Medium: Activity (/transactions) overflows at 320x568 with text scale 2.0** (dark and light). A RenderFlex overflows by 32 px on the right. The repo's overflow_matrix_test only covers 360 @2.0, so its suite misses this.
  - Not proven to come from this round: Transactions was not in my Round 1 matrix.
  - Not located yet: the summary strip, the date labels and the filter-chip row look safe.
  - Repro: pumpAppPage('/transactions', TransactionsPage(), size 320x568, textScale 2.0).
- **R2-2 Low: split remainder can go to an excluded member.** group_split_page.dart, the `payer = d.members.first.name` remainder logic.
  - The remainder goes to the first member even when they are unticked. Their row shows "—", so the rupees vanish from the rows, yet the summary still says "(+₹x to <payer>) · balanced".
  - Repro: an amount that doesn't divide evenly, with the first member unticked. The ₹3,600 mock always divides evenly, so you can't see it today.
  - Expected: give the remainder to the first included member, or to the actual payer only if they are included.
- **R2-3 Low: contrast still below WCAG AA (4.5:1) for 12 px text.** One text on Home (3.38:1) and two on Transactions (3.92:1).

---

# Round 3 (commit 90de952, 20 commits since 66e9c02)

## Counts
- `flutter analyze`: 4 issues, all `info` (the same test-only warnings as before).
- `flutter test`: **661 passed, 1 skipped, 0 failed**.
- `flutter build web`: builds.
- `ui_test_v2/zz_r3_test.dart` (output in r3_out.txt, failures in r3_fail.txt): 23 routes, each at 320x568 @2.0 and 360x740 @1.0 in light and dark, plus three a11y checks (44 px tap targets, labelled tap targets, text contrast) in each theme. 230 tests: **200 passed, 30 failed**:
  - 8 overflow failures (4 screens × 2 themes);
  - 22 contrast failures.
  - **0 tap-target and 0 label failures** on any screen.
- `ui_test_v2/zz_r3_stubs_test.dart`: Export Download, Mark all read, Wi-Fi switch and Try again now. **3/3 pass**, with no crash.
- Chrome deep-link check: **not done**. The widget tests stand in for it.

## Old bugs
| Bug | Status |
|---|---|
| R2-1 Activity overflow at 320 @2.0 | **Fixed**: passes in both themes |
| R2-2 Split remainder | **Fixed**: goes to the first ticked member (group_split_page.dart:43) |
| R2-3 Contrast | **Not fixed, and wider than first reported.** See R3-4 |

## Bugs
### High
- **R3-1 Loans: the headline total contradicts the list on the same screen.** loans_repository.dart:82-83 and 50-80.
  - Steps: open /loans.
  - Actual: total outstanding ₹2,22,500, while the rows are HDFC ₹42L + ₹25,000 + ₹12,500 (≈ ₹43.4L).
  - Expected: the total equals the sum of the rows, or each row's amount is consistent with it.

### Medium
- **R3-2 EMI figures disagree across screens.**
  - Loans shows the HDFC home loan at "₹22,500/mo" and "EMIs this month ₹35,000".
  - Recurring (core/mock/v2_mock_repositories.dart:40-70) shows "Home loan EMI ₹15,000" and a "Car loan EMI ₹7,400", but there is no car loan on the Loans screen.
  - Expected: one consistent set of mock loans.
- **R3-3 Overflow at 320x568 with text scale 2.0** (light and dark). The repo's own matrix doesn't cover 320 @2.0.
  - /register: 25 px on the right.
  - /notifications: 55 px at the bottom.
  - /investments: 18 px at the bottom.
  - /loans: 23 px on the right.
  - Expected: no RenderFlex overflow.
- **R3-4 Small-text contrast below WCAG AA (Flutter textContrastGuideline at 360 px).**
  - Fails in **both** themes: /forgot-password, /home, /budget-plan, /sync-status, /loans, /groups, /categories, /reports.
  - Fails in **light only**: /register, /otp, /profile, /transactions, /notifications, /investments.
  - Most hits are 11-12 px secondary or tertiary text at about 2.0-3.9:1, against 4.5 needed.
  - Caveat: this checker samples the rendered pixels, so the very low ratios (1.4-2.0) may be on tinted chips or gradients rather than plain text.
  - Fix: raise the `textTertiary` / caption roles in `context.bm`, especially in the light theme.

### Low
- **R3-5 SIP figures disagree.**
  - Investments shows "SIPs this month ₹8,000" (investments_repository.dart:52).
  - The Mutual funds row says "3 SIPs · ₹6,000 / month", and Recurring says SIP ₹6,000.
- **R3-6 "Try again now" on Sync always says "Still offline. Changes stay on this phone."** (sync_status_page.dart:383), whatever the real state. This is fine as a mock, but should be tied to the sync state.
- Group split segmented control: 44 px. It passes the project's 44 px rule (noted earlier).

## Stub honesty
- Export Download: the snackbar says "<format> export prepared (preview only)". Honest.
- Mark all read: clears the local unread state with no crash.
- Wi-Fi switch: toggles a local preference with no crash.

## Regression (Home, Activity, Group split, Recurring, Rules, Insights, Receipt)
- No overflow at 320 @2.0 or at 360.
- Tap-target and label checks pass.
- Only the contrast findings (R3-4) remain on Home and Activity.

---

# Round 4 (head 458f1ec, 6 fix commits since 90de952)

## Counts
- `flutter analyze`: 4 issues, all `info` (unchanged).
- **Full** `flutter test`: **699 passed, 1 skipped, 0 failed** (log: ui_test_v2/r4_full.txt).
- `flutter build web`: builds.
- Route matrix (zz_r3_test.dart, same 230 cases; log: ui_test_v2/r4_out.txt): **227 passed, 3 failed** (Round 3: 200/230).
  - 2 failures are a new overflow on /forgot-password (320 @2.0, light and dark).
  - 1 is contrast on /otp in light.
  - Tap-target and label checks: all pass.
- Data check (ui_test_v2/zz_r4_data_test.dart) prints the rendered ₹ figures on Loans, Recurring and Investments.
- Chrome deep-link check: not done.

## R3 bugs re-verified
| Bug | Status | Evidence |
|---|---|---|
| R3-1 Loans total vs rows | **Fixed** | ₹16,10,000 + ₹2,32,000 + ₹25,000 + ₹12,500 = ₹18,79,500 shown; the lent loan (Priya) is counted separately as "owed to me" |
| R3-2 EMIs Loans vs Recurring | **Fixed** | Home ₹15,000 + Car ₹7,400 on both screens; "EMIs this month ₹22,400" = sum. Recurring upcoming ₹30,899 = sum of its rows |
| R3-5 SIP total | **Fixed** | Investments "SIPs this month ₹6,000" = Mutual funds ₹6,000/month = Recurring SIP ₹6,000 |
| R3-6 Sync message | **Fixed** per the commit; the stub test passed in R3. The new message was not re-asserted |
| R3-3 Overflow | **Fixed** on Register, Notifications, Investments, Loans. **New regression on Forgot password** (R4-1) |
| R3-4 Contrast | **Fixed** on 13 of the 14 flagged routes; OTP (light) still fails (R4-2) |

## Bugs
### Medium
- **R4-1 Forgot password overflows at 320x568 with 2.0x text** (light and dark). A RenderFlex overflows by 5.7 px on the right. It passed in Round 3.
  - Likely cause: the R3-4 change in bm_step_indicator.dart, where step labels grew from 10 px w600 to 11 px w700, so the label row of the step indicator is now wider (forgot_password_page.dart:253).
  - Steps: pumpAppPage('/forgot-password', size 320x568, textScale 2.0).
  - Expected: no overflow.

### Low
- **R4-2 OTP (light): one 14 px text at 2.43:1** (needs 3.0:1 for large or bold, 4.5:1 otherwise). Not located; possibly a link or disabled text.
- **R4-3 The text hierarchy is flatter after the colour change** (bm_colors.dart).
  - Dark: textSecondary is now white 78% and textTertiary white 70%, so the two are hard to tell apart.
  - Light: #34304D vs #443F60, also very close.
  - Together with semi-bold captions (bm_text_styles.dart), captions on Home, Activity, Budget and Profile now compete visually with body text. Readability improved; the visual hierarchy is weaker.
  - Suggest a design review rather than a code fix.
- **R4-4 Disabled buttons look less disabled** (bm_button.dart). They now use the `field` fill with textSecondary text instead of the faded default. On Add expense, Save before the form is valid, and on Group split, Save with nobody ticked, a disabled primary button can look like an enabled secondary button.
  - Suggest a visible disabled cue: reduced-opacity border or icon, or a hint line.

## Regression (Home, Activity, Budget, Profile, Add expense)
- No overflow at 320 @2.0 or at 360, in either theme.
- No contrast, tap-target or label failures.
- Only the visual-hierarchy notes above (R4-3, R4-4) apply; they come from code review, not screenshots.

---

# Round 5: final check (head 1c9cfec, 4 commits since 458f1ec)

## Counts
- `flutter analyze`: 4 issues, all `info` (the same test-only warnings since Round 1).
- **Full** `flutter test`: **703 passed, 1 skipped, 0 failed** (ui_test_v2/r5_full.txt).
  - The first attempt was left running and stalled in the tool runner, but the suite itself completed green.
- `flutter build web`: builds (ui_test_v2/r5_build.txt).
- Route matrix (23 routes; 320x568 @2.0 and 360x740; light and dark; 44 px tap targets, labels, contrast): **230 of 230 pass** (Round 4: 227/230).

## R4 bugs re-verified
| Bug | Status |
|---|---|
| R4-1 Forgot password overflow at 320x568 @2.0 | **Fixed**: step labels are Flexible and ellipsize; passes in both themes |
| R4-2 OTP contrast (dimmed Verify) | **Fixed**: opacity 0.72 now passes the contrast check in light and dark |
| R4-4 Disabled buttons | **Fixed**, see below |
| R4-3 Flatter text hierarchy | Not addressed (design note, Low) |

R4-4 detail (ui_test_v2/zz_r5_disabled_test.dart):
- **Save split with nobody ticked:** the button is disabled, with brand fill at 35% and label at 70%, and the amber "Select at least one person" warning shows. Reads as disabled.
- **Add expense Save on an empty form:** the button is **enabled by design**, because the form validates when tapped, so the disabled style never appears there. This is not a bug, but if the design expects a disabled Save until the form is valid, that behaviour is still open.

## Regression
- Forgot password, Register, Budget plan, OTP and the group-split button: no overflow, tap-target, label or contrast failures in either theme.
- No other screen in the matrix regressed.

## Browser
- Chrome deep-link check (/#/rules, /#/insights, /#/receipt, /#/group-split, /#/recurring): **not done**. No static file server was available (no Python), and widget tests cover these routes.

## Final verdict
**PASS for the redesign scope.**
- All Critical, High and Medium bugs from Rounds 1-4 are fixed and verified.
- Open items, Low only:
  - R4-3: secondary and tertiary text colours are close together (design review);
  - the 44 px segmented control is below Android's 48 px (policy decision);
  - Add expense Save is enabled before the form is valid (confirm the intended behaviour).
