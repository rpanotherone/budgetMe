# UX-THEME-7: Home (v1, In review)

File: `ux-theme-7-home.html`. Roles only; no new role. Frames: default (top and scrolled), over budget, empty, 1200 px wide, text scale 1.3; each dark and light.

## Layout
Fixed header (gradient `backgroundGradientStart` to `surface`; greeting, bell, avatar ring, summary card, 3 stat cards) over a scrolling body (AI insight, Top Categories card, Recent Transactions card, 84 px bottom spacer) with the Add-expense FAB floating above `BmBottomNav` (active Home). Components: BmCard, BmPill, BmBottomNav, summary card, category/transaction rows.

## Light decisions
- Summary card = `brandContainer`/`brandContainerBorder` (8 %/24 % brand): text 11.7:1 / 5.5:1 / 4.8:1 (primary/secondary/tertiary, worst case over the gradient start).
- Income / expense / savings values: `successText`, `dangerText`, `accentText`. Transactions: sign + colour.
- Lavender category rows use `accentText` (bar and icon) because lavender is 2.7:1 on white; red/green rows use `danger`/`success` graphics (>=3.2:1) with *Text captions.
- AI insight: amber 12 % tint, `amberText` title (6.0-7.0:1), `textSecondary` body.
- FAB `brand` with `onBrand` icon (6.2:1), shadow in both themes.

## States
Over budget: pill "111% used" (danger + error icon), full `danger` bar, "Over by: ₹6,800" in `dangerText`, insight text changes. Empty: ₹0, 0 % pill (accent), empty cards with icon + "Add expense" secondary button. Pressed/hover/focus follow UX-THEME-1 (cards are not interactive; rows and "See all" use cardHigh hover, accent 16 % pressed, `focusRing`).

## Wide screens: 560 px column confirmed
At 1200 px the 560 px column is centred, 1 px `border` on both edges, outside `background`; FAB and nav are inside the column. Approved value 560 (`BmLayout.maxContentWidth`) works at 1024 and 1200; below 560 the column is the full width.

## Accessibility
Progress bars carry role=progressbar with a value label; the over-budget label says "over budget". Targets 48 dp (bell, "See all", nav items, FAB 56). Text scale 1.3: amounts and captions wrap, stat cards grow, nothing clipped. Currency shown as ₹ with Indian grouping (build currently prints "Rs").

## Open questions
1. Show a third transaction ("Reliance Fresh") in the mock to illustrate negative amounts: fine, data is illustrative only.
2. Empty-state copy: "No spending yet" / "No transactions yet. Add your first expense to see it here." OK?

## v1.1 (FE-045, CTO-approved): large text
Up to 1.3x the header stays fixed. Above 1.3x it scrolls with the content (moves into the scroll body); at 1.5x and above the three stat cards stack one per row; the summary row wraps (pill below the amount). No text-scale clamp: up to 2.0x everything wraps or scrolls; FAB and bottom nav stay fixed (nav labels wrap, targets 48 dp). Frames 1.5x, 2.0x, 2.0x scrolled in `ux-theme-7-home.html#v11`.
Also (FE-042): the bell opens Notifications ("Notifications, N unread"); the bottom nav shows only the 4 tab pages (Home, Plans, Txns, Profile), so the mocks no longer show a Groups tab.
