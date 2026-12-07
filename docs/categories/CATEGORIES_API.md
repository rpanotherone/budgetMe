# Categories API (module 2, backend)

Branch `feature/categories-be` (cut from `v_0.0.1`). Base path `/api/v1` (configurable). Same conventions as `docs/groups/GROUPS_API.md`: every endpoint needs `Authorization: Bearer <access token>` (401 otherwise), bodies are JSON in the usual envelope

    { "success": true|false, "message": "...", "data": ... }      // data is null on failures and on void successes

IDs are UUIDs; a malformed UUID in the path is `400 Invalid request parameter`. Every endpoint lives under a group: `/groups/{groupId}/categories...`.

## Concepts

- **One model for income and expense.** Every category has a `type`, `INCOME` or `EXPENSE` (owner decision: money entries use one table with a type). Migration V4 added the column (`txn_type`, NOT NULL, default `EXPENSE`, so rows that existed before become expense categories).
- **System categories** are seeded once by migration V4 (`group_id NULL`, `is_system true`) and shared by all groups. They have stable ids (`md5('budgetme.category.<key>')` as a UUID, key like `expense.groceries`, `expense.groceries.milk_dairy`, `income.salary`) that are identical in every environment. They are never modified, archived or deleted through the API; a group changes only how it SEES them (see "Overrides").
- **Custom categories** are owned by one group (`group_id` set, `is_system false`). ADMIN and EDITOR create, edit, hide, archive and delete them; VIEWER only reads.
- **Two levels exactly.** A top-level category (parent) can have sub-categories (children); a child cannot have children. Parent and child share the same `type`. A custom child may sit under a system parent (within that group) or under a custom parent of the same group; a system child never has a custom parent (system rows are never re-parented).
- **Personal group.** Works exactly like any other group: every user's PERSONAL group has its own custom categories, overrides and hidden flags, and sees the same system defaults.
- **Tenant isolation.** Every endpoint first runs `GroupAccessService` (`requireMember` for reads, `requireRoleForUpdate(.., EDITOR)` for writes). A non-member (unknown, foreign or archived group) gets the same `404 Group not found` as for a group that never existed. A category id is only resolved inside the scope of the group: system rows plus that group's custom rows. A custom category id from another group is `404 Category not found`; as `parentId` of a new category it is `404 Parent category not found`.

## Endpoints

| Method and path | Who | Success | Notes |
|---|---|---|---|
| `GET /groups/{gid}/categories?type=&includeHidden=&includeArchived=` | any member | 200 tree | `type` = `EXPENSE` or `INCOME` (any case, omitted = both). `includeHidden` and `includeArchived` default to `false`. |
| `POST /groups/{gid}/categories` | ADMIN, EDITOR | 201 category | body `{name, type, parentId?, icon?, color?}` |
| `PATCH /groups/{gid}/categories/{id}` | ADMIN, EDITOR | 200 category | custom: `{name?, icon?, color?, parentId?, makeTopLevel?}`; system: only `{displayName?, icon?, color?}` (the group's override). Absent/null = unchanged; blank string for `icon`, `color` (custom) or `displayName`, `icon`, `color` (system) clears the value / removes the override. |
| `POST /groups/{gid}/categories/{id}/hide` | ADMIN, EDITOR | 200 category | any category (system or custom), for this group only. Idempotent. |
| `POST /groups/{gid}/categories/{id}/unhide` | ADMIN, EDITOR | 200 category | idempotent |
| `POST /groups/{gid}/categories/{id}/archive` | ADMIN, EDITOR | 200 category | custom only. Idempotent. Always allowed even when the category is in use. |
| `POST /groups/{gid}/categories/{id}/restore` | ADMIN, EDITOR | 200 category | custom only. Idempotent. |
| `DELETE /groups/{gid}/categories/{id}` | ADMIN, EDITOR | 200 | custom only, never used, no sub-categories (archived ones count) |

### List response

```json
{ "success": true, "message": "Categories fetched", "data": {
  "counts": { "EXPENSE": 15, "INCOME": 6 },
  "categories": [
    { "id": "...", "parentId": null, "type": "EXPENSE", "name": "Housing & rent", "defaultName": "Housing & rent",
      "icon": "home", "color": "#8B5CF6", "isSystem": true, "hidden": false, "archived": false, "overridden": false,
      "sortOrder": 10, "childCount": 3,
      "children": [ { "id": "...", "parentId": "<parent id>", "type": "EXPENSE", "name": "Rent", ... , "childCount": 0 } ] }
  ] } }
```

- `name`, `icon`, `color` are the EFFECTIVE values for this group (the override for a system category, otherwise the category's own). `defaultName` is the shared name of a system category (null for custom ones), for a "renamed from" hint. `overridden` is true when the group set a name, icon or colour override.
- `children` appears only in the tree (a child has no `children` key). A single-category response (create, patch, hide, ...) has no `children` key either.
- `childCount` = sub-categories that are not archived (hidden ones included).
- `counts` = number of TOP-LEVEL categories per type, following `includeHidden` / `includeArchived` but ignoring the `type` filter, so both tab labels come from one call. Tabs: call with `?type=EXPENSE`, read `counts` for the labels.
- Default tags in the UI ("Default"): `isSystem`.
- **Order** (stable, documented): at every level the system defaults first, in their seed order (`sortOrder`, 10, 20, ... per level and type), then the group's custom categories alphabetically by name (case-insensitive, id as tie-break).
- Hidden: a hidden category is left out of the normal list; a hidden PARENT takes its children with it. `?includeHidden=true` returns them all with `hidden: true` (manage screen). Archived: left out unless `?includeArchived=true`.

## Rules

| Rule | Behaviour |
|---|---|
| Name | `NameRules`: trimmed, NFC, 1-100 characters, no control characters, at most 400 UTF-8 bytes. Same rules for `displayName`. |
| Icon | One of `CategoryIcons.KEYS` (single constant, 18 keys, the Material icon names of the Flutter icon manager without `_rounded`): `restaurant, delivery_dining, shopping_cart, directions_car, monitor_heart, home, business, flight, tv, menu_book, paid, card_giftcard, local_cafe, music_note, bolt, local_hospital, local_gas_station, sports_soccer`. Case-sensitive, no trimming. Optional (null). 400 otherwise. |
| Colour | Strict `#RRGGBB` (the column is `varchar(7)`, so palette keys cannot be stored); stored upper-case. `CategoryColors.PALETTE` lists the approved chart palette (the seed uses only these) but any strict hex is accepted (custom colour). Optional. 400 otherwise. |
| Sibling names | Unique among the non-archived siblings (same parent or both top-level, same type) of one group, case-insensitive, system names included: a group cannot create `groceries` beside system `Groceries`. A rename (`displayName`) is checked the same way; both the effective and the original system name count, so renaming Groceries to Food does not free `Groceries`. Archived names can be reused (restoring then needs the name to be free). 409 `A category named 'X' already exists here`. Checked in the service under the group row lock; the unique indexes `uq_categories_custom_sibling_name` / `uq_categories_system_sibling_name` are the safety net. |
| Depth | A parent must be a top-level category (400 `Sub-categories cannot have their own sub-categories (two levels only)`), a category cannot be its own parent (400), a category that has sub-categories cannot be moved under another parent (409). |
| Type | `type` is fixed at creation (not editable); a child must have its parent's type (400). |
| Parent | Must be in scope of the group (404 otherwise) and not archived (409). |
| Archive | Custom only (system: 409 "hide them instead"). 409 while the category has non-archived sub-categories ("Archive or move them first"). Allowed even when used by transactions, budgets or plans. Archived categories vanish from lists and pickers, the row and its name stay, so old data still resolves. Editing an archived category is 409 (restore first). Restore: 409 if the parent is archived or the name is taken. |
| Delete | Custom only. 409 for system rows, when any sub-category exists (even archived), and when the category is used by `transactions.category_id`, `budget_allocations.category_id` or `plans.plan_category_id` ("Archive it instead"). The check is `CategoryRepository.isInUse`; later modules that add a table with a category reference must extend that query. Its override rows are deleted with it. |
| Hide | Any category, per group, via the override table. Hiding never affects other groups or the data. |

## Roles

| Action | VIEWER | EDITOR | ADMIN |
|---|---|---|---|
| List (also `includeHidden`, `includeArchived`) | yes | yes | yes |
| Create, edit, override, hide/unhide, archive/restore, delete | 403 | yes | yes |

## Errors

| Status | When |
|---|---|
| 400 | bad name/icon/colour/type, empty PATCH, `name`/`parentId`/`makeTopLevel` sent for a system category, `displayName` sent for a custom one, `parentId` together with `makeTopLevel`, depth or type violation, malformed JSON/UUID/flag |
| 401 | no/invalid token |
| 403 | member with role VIEWER on any write |
| 404 | `Group not found` (not a member, unknown or archived group), `Category not found`, `Parent category not found` (other group's custom id, unknown id) |
| 409 | duplicate sibling name, system category archive/restore/delete, archive with active sub-categories, delete when used or with sub-categories, restore with archived parent, edit of an archived category, move of a category that has sub-categories, archived parent |

## Override model (system categories)

Table `category_group_settings (group_id, category_id, display_name, icon, color, hidden)`, `UNIQUE (group_id, category_id)`, FKs to `groups` and `categories` (`ON DELETE CASCADE`), colour check `#RRGGBB`. A row exists only while it carries something (an override or `hidden = true`): when the last override is cleared and the category is unhidden the row is deleted. The shared category row is never written. Custom categories keep their own name/icon/colour on the category row; for them the table holds only the `hidden` flag (override fields on a custom row are ignored).

## How later modules (budgets, plans, transactions) use categories

1. Store the plain `category_id` (FK to `categories.id`). It can point to a system row or to a custom row of the same group. When a module saves a row for group G with a category, resolve it with the same scope rule: the category must be a system row (`group_id IS NULL`) or have `group_id = G` (e.g. `CategoryRepository.findAllInScope(G)`, or a new query with that predicate), and not be archived for new data; otherwise answer 404/400. Never accept a category by id alone.
2. Transactions use the category's `type` (`INCOME`/`EXPENSE`) to match the entry type; check it when saving.
3. Resolve display names with the group's overrides: effective name = `category_group_settings.display_name` for `(group, category)` when the category is a system row and the value is not null, else `categories.name`; same for icon and colour (`CategoryMapper.effectiveName/Icon/Color`). Archived categories still resolve (the row stays): show their name on old data, just do not offer them in pickers (`archived_at IS NULL` and not hidden for the group).
4. Add the new table/column to `CategoryRepository.isInUse` so delete keeps refusing used categories.
5. Reports that roll up by parent use `categories.parent_id` (two levels only).

## Database (migration V4)

- `categories`: `type txn_type NOT NULL DEFAULT 'EXPENSE'`, `sort_order integer NOT NULL DEFAULT 0`, `archived_at timestamptz`; `ck_categories_not_own_parent`; `ck_categories_color_hex` (NOT VALID: checked for new/changed rows only); unique indexes `uq_categories_custom_sibling_name` (group, parent-or-zero, type, `lower(name)`, partial: custom and not archived) and `uq_categories_system_sibling_name` (system rows); `idx_categories_group_type`.
- Existing rows: type `EXPENSE`, sort 0; a row without group that was not marked system is marked system (the pairing the API relies on). If rows with equal names under one parent already exist, creating the unique index would fail; the application never created categories before this module.
- `category_group_settings` (see above).
- Seeded tree (72 rows, 21 top-level; fixed keys, order in steps of 10):
  - EXPENSE: Housing & rent (Rent, Maintenance & repairs, Furniture & appliances); Groceries (Vegetables & fruits, Milk & dairy, Kirana & staples); Dining out (Restaurants, Cafes & chai, Food delivery); Transport (Fuel, Public transport, Cab & auto, Vehicle service); Utilities & bills (Electricity, Mobile & internet, Water, Cooking gas, DTH & cable); Health (Doctor & hospital, Medicines, Fitness); Education (School & college fees, Books & stationery, Courses); Shopping (Clothing, Electronics, Home & kitchen); Entertainment (Movies & OTT, Music, Games & sports); Travel (Tickets & fares, Hotels & stays); EMI & loans (Home loan EMI, Vehicle loan EMI, Personal loan EMI, Credit card bill); Insurance (Health insurance, Life insurance, Vehicle insurance); Gifts & donations (Gifts, Charity & donations); Personal care (Salon & grooming, Cosmetics & toiletries); Other.
  - INCOME: Salary (Monthly salary, Bonus & incentives, Overtime); Business (Sales, Freelance & consulting); Interest & dividends (Bank interest, FD interest, Dividends); Gifts received; Refunds; Other income.

## Frontend notes

- The Flutter icon manager and chart palette have no string keys today (icons and colours are picked by list index). The API uses the icon keys above and `#RRGGBB`; the app needs a key -> `IconData` map (and may show the palette as hex swatches). Icons the seed would like but the icon manager lacks (the seed falls back to the closest offered icon): `shopping_bag`, `work`, `savings`, `lightbulb`, `laptop_mac` (used by the current mock data), plus nothing for insurance, personal care, refunds or "other".
- The mock "Spent / budget" figures on the Categories page come from budgets/transactions (modules 4-5), not from this API.

## Tests

Backend only; Postgres from `ScratchDb` (`SPENTICALS_TEST_REQUIRE_PG=true`), memory stores.

| Class | What |
|---|---|
| `CategoryValidatorTest`, `CategoryMapperTest`, `CategoryServiceImplTest` | unit tests of every rule (validation, effective values, order, hidden/archived filtering, counts, depth, type, uniqueness, overrides, archive/restore/delete rules, roles) |
| `CategoryControllerTest` | status codes, validation and error bodies (standalone MockMvc) |
| `CategoriesApiE2ETest` | every endpoint on the real app and Postgres: seeded tree, create/patch/override/hide/archive/restore/delete, roles (VIEWER 403, EDITOR ok), in-use rules with real transaction, budget-allocation and plan rows, uniqueness, depth, validation |
| `CategoriesCrossTenantE2ETest` | outsider gets the identical 404 as for a ghost group on every endpoint and changes nothing; a category id of group A under group B is 404; system rows unchanged through every endpoint; overrides invisible to other groups |
| `CategoriesConcurrencyE2ETest` | parallel creates of one sibling name (one 201, rest 409), editors racing, system-name race, rename vs create, archive parent vs create child |
| `CategoriesV4MigrationTest` | V4 on top of V1-V3 with data, seed contents and shape, every seeded icon/colour passes the validator, database constraints |
| `FlywayMigrationTest` | updated for V4 (history, tables) |
