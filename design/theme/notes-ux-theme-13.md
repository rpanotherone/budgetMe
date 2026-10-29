# UX-THEME-13: Master page, Categories (v1, In review)
File `ux-theme-13-master-categories.html`. Pattern for all master pages (MasterPageShell, MasterToggle, MasterSectionLabel, MasterIconRow, MasterStatGrid). Frames: list (with hover row), Custom tab empty, add form default and error, text 1.3; dark and light.
- Shell gets the consistent top-left Back arrow (48 dp, "Back"); no bottom nav on non-tab screens (FE-042). Add button 48.
- MasterToggle: track = field (today black 22 %), selected brand + onBrand; tablist semantics.
- Rows: tile 38, title, caption, chevron or amount pill; children indented; hover/pressed/focus states.
- Form: name field, Colour and Icon selects, colour swatches (selected = ring + check), parent select, Save Category.
- Data colours: proposal to store a palette key (red, amber, green, lavender, blue, brand) not a hex so light/dark variants apply. Backend/data decision needed.
- Text scale (FE-045): rows wrap, pills under the title at 1.5x+, toggle wraps to two rows at 2.0x.
- Questions: (1) palette key vs hex for category colours; (2) one shared Back behaviour for every master page.
