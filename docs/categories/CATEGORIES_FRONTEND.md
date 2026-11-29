# Categories frontend (module 2, Flutter)

Branch `feature/categories-fe` (cut from `v_0.0.1`, which has the Groups module and the Categories backend). The contract is `CATEGORIES_API.md`; this note describes how the Flutter code is organised and how other modules should read categories. Everything in `docs/POST_MVP_BACKLOG.md` is out of scope.

## Layout

| Path | What |
|---|---|
| `lib/features/categories/data/category_models.dart` | `CategoryType` (EXPENSE / INCOME), `Category` (id, parentId, type, effective name / icon / colour, defaultName, isSystem, hidden, archived, overridden, sortOrder, childCount, children), `CategoryList` (tree + `counts` per type, `ofType`, `find`, `parentNameOf`), `CategoriesQuery` (value-equal key of a list call). |
| `data/category_failure.dart` | Sealed `CategoryFailure` and `mapCategoryError`: 400 validation, 401, 403 forbidden, 404 not found (`isGroupMissing` tells `Group not found` from `Category not found` by the word "group", the API has no error codes), 409 conflict (server message kept verbatim), anything else unavailable. `toString()` is the message. |
| `data/categories_repository.dart` | `CategoriesRepository` interface (list, create, update, hide, unhide, archive, restore, delete), `HttpCategoriesRepository` over the shared authenticated Dio, `categoriesRepositoryProvider`. `update` sends only the fields given: null = unchanged, `''` clears (system override or custom icon/colour), `makeTopLevel`. |
| `data/mock_categories_repository.dart` | `MockCategoriesRepository`: in-memory test double with the server rules (roles per group, group scope, two levels, type, sibling-name 409, override model, hidden, archive / restore / delete rules, `inUse`, order, counts). Used by widget tests only. |
| `application/categories_providers.dart` | `categoryListProvider(CategoriesQuery)`: autoDispose `FutureProvider.family` (loading, data, error; empty is an empty list). |
| `lib/features/groups/application/groups_providers.dart` | Added `selectedGroupIdProvider` and `currentGroupProvider` (see below). |
| `presentation/pages/categories_page.dart` | The Categories screen. |
| `presentation/widgets/` | `category_rows.dart` (row, menu rules), `category_form.dart` (add category / sub-category), `category_actions.dart` (`runCategoryAction`, `reportCategoryFailure`, `refreshCategories`). |
| `lib/features/icons/presentation/pages/icon_manager_page.dart` | The Icon manager ("Edit category"). |
| `lib/features/icons/data/category_icons.dart` | Icon key map. |
| `lib/features/icons/presentation/widgets/category_visuals.dart` | `CategoryGlyph` (icon tile), `CategoryColorPicker`, `CategoryIconPicker`. |
| `lib/core/theme/category_colors.dart` | Hex helpers and the swatch list. `BmColors.categoryHexPalette` (in `bm_colors.dart`) holds the hex values. |

Shared code touched outside the feature: `ApiEndpoints` (category paths), `validateCategoryName` in `validators.dart` (1-100 characters, no control characters, at most 400 UTF-8 bytes, as the backend NameRules), `GroupRole.canWrite` and `Group.canEditCategories`.

## Which group is used

Categories belong to a group. `currentGroupProvider` (in the Groups feature) resolves it: the group the user picked (`selectedGroupIdProvider`, in memory only) while they are still a member, otherwise their PERSONAL group, otherwise the first group. So a new session starts in the personal group. The Categories screen shows a small bar with the group name and the user's role; when the user has more than one group the bar opens a "Choose a group" dialog. Budgets, plans and expenses should read the same provider so the whole app works in one group at a time.

## Icon and colour keys

- The backend stores `icon` as a key from `CategoryIcons.KEYS` and `color` as strict `#RRGGBB`. `categoryIconOptions` lists exactly those 18 keys (restaurant, delivery_dining, shopping_cart, directions_car, monitor_heart, home, business, flight, tv, menu_book, paid, card_giftcard, local_cafe, music_note, bolt, local_hospital, local_gas_station, sports_soccer) with a spoken label and the Material glyph. `categoryIcon(key)` returns the glyph, or the neutral `Icons.category_rounded` for null, blank, unknown or differently cased keys (never throws).
- `colorFromHex(hex)` returns a `Color`, or null for anything that is not strict `#RRGGBB`; `categoryColorOrNeutral` falls back to the secondary text colour. Raw colours stay in `core/theme` (the source guard bans `Color(0x` elsewhere).
- Swatches: `categoryColorOptions` = the nine theme-independent members of the chart palette (`BmColors.categoryHexPalette`, same as backend `CategoryColors.PALETTE`; `chartBlue` is theme dependent and not stored). A test proves the hex list equals `chartPalette[1..9]` in both themes and equals the backend palette. A colour outside the palette (a custom colour saved by another client) is shown as one extra selected swatch.
- Do NOT add icon keys on the frontend that the backend validator rejects: saves would answer 400. Add the key to `CategoryIcons.KEYS` first, then to `categoryIconOptions` (the test `category_visuals_test.dart` keeps both lists equal).

## Screens

### Categories (`/categories`)

- Tabs `Expense · N` / `Income · N`, N from the API `counts` (top-level categories, hidden included, archived excluded). One list call (both types, `includeHidden=true`) feeds both tabs.
- One card per tab: each top-level category with its sub-categories indented. System categories carry a `Default` tag; a renamed one shows `Renamed from <default name>`; a parent shows its sub-category count. Hidden categories are dimmed (faded tile, secondary text colour, so contrast stays) with a `Hidden` tag and an `Unhide` action; children of a hidden parent are dimmed with it.
- `Show archived` switch loads the archived ones (`includeArchived=true`) into an "Archived" section (restore, delete); an archived sub-category of an active parent shows `In <parent>`.
- Actions menu (`Actions for <name>`), ADMIN and EDITOR only: Edit name, icon and colour (opens the Icon manager), Add sub-category (top-level only), Hide / Unhide, Archive and Delete (custom only; a system category never offers them). Delete asks first and shows the server 409 message in a dialog ("... Archive it instead"). A VIEWER sees no menu, no add button and no Unhide / Restore.
- Add category / sub-category form: name (validated like the backend, server 400 / 409 shown under the name, e.g. "A category named 'X' already exists here"), type (Expense / Income, fixed to the parent's type for a sub-category), parent (top-level categories of that type, or none), colour, icon.
- No spent or budget amounts: they belong to modules 4 and 5 and are not invented.

### Icon manager (`/categories/:id/edit`)

- Title "Edit category". The category comes from the route parameter and the list API (there is no single-category endpoint); an unknown id shows "Category not found" with a way back.
- Preview with the real name (updates as the name is typed), Name field, Search icons (filters the 18 icons by label), COLOUR section then ICON section (as the mockup), `Use this icon`.
- Saving sends only what changed through `PATCH`: a custom category edits `name`, `icon`, `color`; a system category saves the group's override (`displayName`, `icon`, `color`). Typing the default name back clears the name override (blank string). `Reset to default` (system category with an override) clears name, icon and colour with blank strings. Success shows "Category updated." and goes back; nothing changed shows "No changes to save." without a call.
- VIEWER and archived categories open read only with an explanation and a disabled button.

### Error handling

| Case | Behaviour |
|---|---|
| Load fails (network, 5xx) | Error state with Retry |
| 404 `Group not found` (load or action) | "That group is no longer available to you."; the selection resets to the personal group |
| 404 category | List refreshed, "That category no longer exists." (Icon manager: back to the list) |
| 403 | Dialog "Not allowed" with the server message and "Your role may have changed."; groups and categories reload so the buttons match the role |
| 409 | Dialog "This cannot be done yet" with the server message verbatim (a duplicate name on a form is shown under the name) |
| 400 | Message under the name, or in a banner |

## How other modules should read categories

1. Take the group from `currentGroupProvider`.
2. For pickers read `categoryListProvider(CategoriesQuery(groupId: g.id, type: CategoryType.expense))`: the defaults `includeHidden: false, includeArchived: false` leave out hidden and archived categories, so they are not offered. Offer top-level categories and their `children`; both levels are selectable.
3. Store the category `id` only. To show an old row (even an archived or hidden category), resolve the id with `includeHidden: true, includeArchived: true` and `CategoryList.find(id)`; its `name`, `icon`, `color` are already the group's effective values.
4. Draw it with `CategoryGlyph(icon: c.icon, color: c.color)` (or `categoryIcon(c.icon)` and `colorFromHex(c.color)` yourself); never switch on icon strings.
5. After a module changes categories, call `refreshCategories(ref)` (invalidates every list).

## Tests (`frontend/test`)

`features/categories/categories_repository_test.dart` (every endpoint, request bodies, every status mapping, malformed bodies), `categories_pages_test.dart` (every state of both screens: loading, empty, error, data, VIEWER / EDITOR / ADMIN, hidden, archived, 400 / 403 / 404 / 409 messages, add form, saving, layout in both themes), `categories_router_test.dart` (real router, deep links, default-deny guard), `category_visuals_test.dart` (icon keys, palette, fallbacks). The new routes are in the a11y matrices (`a11y_baseline`, `overflow_matrix`, `r3_contrast`, `r3_matrix`), the `test/ui` matrices (`allScreens`), `router_matrix_test` and `master_back_test`. `test/support/categories_fakes.dart` gives `categoriesOverrides()`; `page_harness` and `ui_harness` include it.

## Backend notes found while wiring (no backend code changed)

- The API has no single-category `GET`; the Icon manager loads the list with hidden and archived included and finds the id.
- 404 for a missing group and a missing category differ only by message text, so the client reads the leading word "Group".
- Icons the seed would like but the 18 keys lack (see the report of this step): `shopping_bag`, `work`, `savings`, `lightbulb`, `laptop_mac`, plus insurance, personal care, refunds and "other".
