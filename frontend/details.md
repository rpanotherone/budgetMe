Now I have a thorough understanding of the project. Let me build the visual explanation.Now I have all the info I need. Let me build a comprehensive visual explanation.Here's a full breakdown of the project and the Auth module in detail:

---

## Project overview

This is a **Flutter (Dart)** app called **Spenticals** — a personal finance manager. It follows a clean **feature-first architecture** with a shared `core/` layer.

### Overall layout

The code is split into two main zones:

**`core/`** — infrastructure shared by every feature. It has four sub-layers:
- `config/` — `AppConfig` reads environment variables injected at build time via `--dart-define` (API URL, timeouts, logging toggle). An `AppEnvironment` enum handles `local / dev / staging / prod`.
- `network/` — a `dioProvider` (Riverpod `Provider<Dio>`) builds a configured Dio HTTP client, watching `appConfigProvider` for the base URL and timeouts. If `enableNetworkLogs` is true, it attaches a `LogInterceptor`.
- `security/` — a `secureStorageProvider` wraps `flutter_secure_storage` for encrypted token storage.
- `theme/ + widgets/` — a custom design system: `AppColors`, `AppTextStyles`, `AppRadius`, `AppSpacing`, and a library of reusable `Bm*` widgets.

**`features/`** — each feature is self-contained under its own folder (e.g. `auth/`, `home/`, `budgets/`, `transactions/`, `reports/`, and 10+ more). Each follows Flutter's standard `presentation/pages/` structure.

---

## Auth module — deep dive

The auth module has **three pages** wired together via `go_router`:

### 1. `RegisterPage`
A `StatelessWidget` wrapped in `BmScreen`. It renders a scrollable form with:
- `BmTextField` for name, email, phone (+91 prefix), and password
- A live `LinearProgressIndicator` for password strength (hardcoded to 0.85 / "Strong" — state management to be wired up)
- A `BmButton` that calls `context.go('/otp')` on tap
- Terms & Privacy links using `Text.rich` with inline `TextSpan` styling

### 2. `OtpPage`
- Shows a branded icon box (brand color with opacity border)
- `BmOtpBoxes` — a custom 6-cell OTP input widget (takes `values` and `activeIndex` as props)
- A `BmCard` shows a countdown timer styled in amber
- Three delivery options (WhatsApp, SMS, Email) rendered as a row of `_DeliveryOption` private widgets — each is a `BmCard` with an icon + label
- On "Verify OTP", navigates to `/home`

### 3. `ForgotPasswordPage`
- Uses `BmStepIndicator` to show a 3-step wizard: "Identify → Verify OTP → New password"
- Email/Phone toggle rendered as two `BmButton` variants (primary vs secondary) side-by-side
- A `BmCard` shows an inline success hint ("Account found…") with a teal info icon
- Back button uses `context.go('/register')`

---

## Shared design system widgets

All pages are built on these reusable `Bm*` widgets:

- **`BmScreen`** — a `Scaffold` with a `Container` (flat dark `#1A1030` surface, optional gradient), wrapped in `SafeArea` + padding. The single layout root for every page.
- **`BmTextField`** — a labeled `TextField` with optional leading icon, prefix text, trailing widget, and obscure-text support. All styled via `AppColors.field` + `AppTextStyles`.
- **`BmButton`** — supports four variants (`primary`, `secondary`, `ghost`, `danger`) via a `switch` expression on background/foreground colors. Full-width by default.
- **`BmOtpBoxes`** / **`BmStepIndicator`** / **`BmCard`** / **`BmPill`** — purpose-built display components.

---

## Key patterns

- **State management**: Riverpod (`flutter_riverpod`) — every dependency (Dio, config, secure storage) is a `Provider`.
- **Routing**: `go_router` with a flat `GoRouter` definition in `router.dart`, all routes named and declared at the top level.
- **No business logic in pages yet**: All pages are currently `StatelessWidget` with hardcoded data — the data layer (repositories, use cases) is not yet implemented, making this primarily a **UI prototype**.
- **Dark-first design**: `AppColors` is entirely dark (`midnight #0F0A1E`, `surface #1A1030`) with white text at three opacity levels.

Click any box in the diagram above to ask me to go deeper on that specific part.

Now I have everything. Let me build a thorough interactive visual breakdown.Now I'll build two focused visuals: first the widget tree / structural diagram, then an interactive widget breakdown.Now let's look at each class and widget in detail, section by section.

---

## `ProfilePage` — the root widget

`ProfilePage` is a `StatelessWidget` registered at the `/profile` route in `router.dart`. Its `build()` returns a raw `Scaffold` (not `BmScreen`, unlike auth pages) — this is intentional because the profile page needs a custom gradient header and a bottom nav bar, so it manually controls the full layout with `backgroundColor: AppColors.surface`.

The `Scaffold` body is a `Column` with three children stacked vertically: the gradient header, the stats strip, and an `Expanded` scrollable body. `BmBottomNav` sits below everything as a fourth child.

---

## Section 1 — the gradient header `Container`

This is the most visually distinctive part. It's a plain `Container` with:

```dart
decoration: BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A0F6E), AppColors.surface],
  ),
)
```

The top padding is computed dynamically using `MediaQuery.paddingOf(context).top + 16` — this is how Flutter respects the device's status bar / notch without using `SafeArea` (which would add its own opaque background and break the gradient).

Inside, a `Column` holds:
- An `Align(alignment: Alignment.centerRight)` wrapping a `BmButton('Edit', variant: secondary, fullWidth: false)` — the `fullWidth: false` is important, it makes the button size itself to its content instead of stretching.
- The avatar: a 72×72 `Container` with `BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient([brand, amber]))` acting as a colored ring. Inside is a `CircleAvatar` with `backgroundColor: AppColors.surface` and text "RS" — the avatar ring is purely a padding + gradient trick on the outer container, not a real border.
- Name and email as plain `Text` widgets using `AppTextStyles`.
- A `Wrap(spacing: 8)` with two `BmPill` widgets: "Premium" in lavender and "Verified" in success green.

---

## Section 2 — `_ProfileStats` (private widget)

This is a private class (prefixed `_`, so it's file-scoped and not exported). It renders a horizontal row of three stats inside a `DecoratedBox` with a bottom border line.

```dart
class _ProfileStats extends StatelessWidget {
  // DecoratedBox → Row → _ProfileStat × 3
}
```

Each `_ProfileStat` takes `value`, `label`, and an optional `last` boolean. The `last` flag controls whether a right-side `Border` divider is shown — the last item skips it to avoid a trailing line. Each stat is an `Expanded` widget (so they share width equally) with a vertical `Column` of the number and label.

Values are hardcoded (`'3'`, `'2'`, `'142'`) — no data layer is wired yet.

---

## Section 3 — scrollable body with `_SectionLabel`, `BmCard`, and `BmSettingsTile`

The body is `Expanded → SingleChildScrollView → Column`. It contains two grouped sections.

**`_SectionLabel`** is a tiny private widget that renders the uppercase section header like "PREFERENCES":

```dart
Text(label.toUpperCase(), style: TextStyle(
  color: AppColors.textTertiary,
  fontSize: 11,
  fontWeight: FontWeight.w800,
))
```

**`BmCard`** wraps each group. When used here, it's given `padding: EdgeInsets.zero` because the individual `BmSettingsTile` items manage their own internal padding — if the card had padding too, there'd be a double-indent.

**`BmSettingsTile`** is the most detailed shared widget used here. Each tile is a `DecoratedBox → Padding → Row` with three zones:
- A 32×32 icon box: `DecoratedBox` with `iconColor.withValues(alpha: 0.16)` background and `BorderRadius.circular(AppRadius.xs)` — creates the tinted icon badge.
- An `Expanded` column with a bold title (13px) and optional muted subtitle (11px).
- A trailing widget — defaults to a `chevron_right` icon, but can be overridden. The biometric tile passes in `_SwitchMock()`.

The `showDivider` parameter controls whether a `Border(bottom: ...)` is painted on the tile's outer `DecoratedBox` — the last tile in each group passes `showDivider: false` to avoid a double-bottom-border with the card.

---

## `_SwitchMock` — a static toggle

This is a hardcoded visual-only toggle widget (no state). It's a rounded `DecoratedBox` in `AppColors.success` with a white `CircleAvatar` aligned to the right — simulating an "on" state. There's no `GestureDetector` or `StatefulWidget` yet, so it can't actually be toggled.

---

## `BmBottomNav` — shared navigation bar

This widget lives in `core/widgets/navigation/` and is used across multiple pages. It takes `activeIndex` (4 = Profile tab). Internally it defines a local `_NavItem` class (also private, file-scoped) holding icon, label, and route.

It maps the item list with `.asMap().entries.map(...)` to get both index and value simultaneously — this is how it compares `entry.key == activeIndex` to decide active vs inactive styling. Active items use `AppColors.brand` (purple) and `FontWeight.w700`; inactive use `AppColors.textTertiary` and `w500`.

Each tab is an `InkWell → Padding → Column(icon + label)`. Navigation is handled with `context.go(route)` from `go_router`.

---

## `BmPill` — badge widget

```dart
DecoratedBox(
  decoration: BoxDecoration(
    color: color.withValues(alpha: 0.18),  // semi-transparent tint
    borderRadius: BorderRadius.circular(999),  // fully rounded
  ),
  child: Padding(...) → Row(icon + Text)
)
```

One subtle detail: the text color has a special case — `color == AppColors.brand ? AppColors.lavender : color`. This is because `brand` (#6C2EFA) is too dark and low-contrast on its own tinted background, so it falls back to the lighter `lavender` (#A78BFA).

---

## Key things to notice about this module

The user module is a **pure UI prototype** — no `StatefulWidget`, no Riverpod provider reads, no API calls. Every value (name, email, stats) is hardcoded. The `onPressed` callbacks for Edit and Sign Out are empty `() {}` lambdas. The switches don't toggle. This pattern is consistent with the rest of the project — the data layer hasn't been wired in yet.

The separation between `ProfilePage` (public, in `features/`) and the four private helper widgets (`_ProfileStats`, `_ProfileStat`, `_SectionLabel`, `_SwitchMock`) is intentional Flutter convention: if a widget is only ever used in one file, make it private with `_` so it can't accidentally be imported elsewhere.