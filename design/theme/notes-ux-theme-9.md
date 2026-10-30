# UX-THEME-9: Add expense (v1, In review)
File `ux-theme-9-add-expense.html`. Matches the existing Phase 2 form; adds states. Frames: default, validation errors, recurring + receipt attached, receipt too large, saving, category/date/plan pickers, unsaved-changes dialog, text 1.3; dark and light.
- Non-tab screen: Close (X, 48 dp, "Close") top-left; no bottom nav. Close or Back with changes opens "Discard changes?" (Keep editing / Discard).
- Category tiles are a radio group (selected = ring + check badge + cardHigh). Utilities uses new proposed role `chartBlue` (dark #93C5FD, light #1D4ED8 derived; blue-300 is 1.8:1 on white) = first chartPalette member.
- Receipt: placeholder only (capture/upload is a later module): dashed drop area, attached row with remove (48), error for > 10 MB. Recurring: Daily/Weekly/Monthly/Yearly chips + Ends field.
- Validation (final, CTO round 5): amount > 0 and Category are required; Description is optional (label "Description (optional)"); messages with icon and role alert; focus to first invalid control.
- Over-budget warning kept as today (danger tint + dangerText), live status.
- Saving: busy button; success SnackBar "Expense saved".
- Text scale (FE-045): scroll view; Receipt/Recurring become one column at 1.5x+.
- Decided (round 5): Description optional; chartBlue approved. Amount editing assumes a numeric keypad with a ₹ prefix.
