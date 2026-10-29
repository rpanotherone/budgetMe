# UX-THEME-8: Transactions list (v1, In review)
File `ux-theme-8-transactions.html`. Roles only. Frames: populated, empty, no results, loading skeleton, error, text 1.3; dark and light.
- Income vs expense: sign (+/-), *Text colour, tile; never colour alone.
- Filter chips: 32 px visual with 48 dp hit area; selected = 1.5 px accentText ring + check (today only tinted). Neutral chip for Expense (field + textSecondary).
- Glyph tone rule: dark graphic roles (today), light *Text roles.
- Search 48 high with borderStrong; icon buttons 48.
- States have one action each (Add expense, Clear filters, Retry); skeleton pulses (static with reduce-motion), aria-busy.
- Text scale (FE-045): rows wrap in three lines, totals stack at 1.5x+, page scrolls.
- Questions: (1) neutral Expense chip + ring selection OK? (2) meta icons (Receipt/Recurring/Verified) at 12 px decorative OK?
