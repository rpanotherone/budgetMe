# UX-THEME-10: Budget plan (v1, In review)
File `ux-theme-10-budget-plan.html`. Frames: Allocate (default, over-allocated, fully allocated, empty), allocation editor sheet, Review with progress bars and over-budget, text 1.3; dark and light.
- Non-tab screen: Back 48 dp top-left. Steps Details / Allocate / Review (BmStepIndicator).
- Unallocated line changes label and colour by state (amberText / successText / dangerText) with a banner and disabled Continue when over-allocated.
- Review bars: 8 px on field, fill success / amber / danger by state, alert threshold tick, textual status ("Over by ₹400"), role progressbar.
- Add category dashed box and its label use accentText (today brand: 2.7:1 on dark raised surfaces).
- Allocation amount pills use tone tints with *Text labels; glyph tone rule for tiles; Utilities = chartBlue.
- Text scale (FE-045): rows wrap, page scrolls; pills move under the name at 1.5x+.
- Questions: (1) Review step content (spent vs allocation) is new; confirm data source. (2) DECIDED (round 5): thresholds 75 / 80 / 90, default 80 (50 dropped).
