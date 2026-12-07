'use strict';
// Generates the HTML mockups and tokens.md from roles.js + contrast.js.   Usage: node design/theme/build.js
const fs = require('fs');
const path = require('path');
const { roles, darkA11yOverrides } = require('./roles');
const V = require('./src/v11');
const C = require('./contrast');
const { shell } = require('./src/lib');
const ux1 = require('./src/ux1');
const ux2 = require('./src/ux2');
const auth = require('./src/auth');
const home = require('./src/home');
const b2 = require('./src/batch2');
const b3a = require('./src/b3a');
const b3b = require('./src/b3b');

const out = (f, s) => fs.writeFileSync(path.join(__dirname, f), s);
const res = C.run();

out('ux-theme-1-tokens.html', ux1.build());
out('ux-theme-2-toggle.html', ux2.build());
out('ux-theme-4-auth.html', auth.build());
out('ux-theme-7-home.html', home.build());
out('ux-theme-11-profile.html', b2.buildProfile());
out('ux-theme-12-edit-profile.html', b2.buildDialog());
out('ux-theme-5-otp.html', b2.buildOtp());
out('ux-theme-6-forgot.html', b2.buildForgot());
out('ux-theme-3-onboarding.html', b3a.build3());
out('ux-theme-8-transactions.html', b3a.build8());
out('ux-theme-9-add-expense.html', b3b.build9());
out('ux-theme-10-budget-plan.html', b3b.build10());
out('ux-theme-13-master-categories.html', b3b.build13());

// ---------- index.html ----------
const hasShot = (f) => fs.existsSync(path.join(__dirname, 'shots', f));
const shotPair = (a, b) => (hasShot(a) && hasShot(b))
  ? `<div class="pair" style="margin:10px 0"><div><img src="shots/${a}" alt="dark" style="max-width:100%;border-radius:10px;border:1px solid #9C93B8"><p class="cap">Dark</p></div><div><img src="shots/${b}" alt="light" style="max-width:100%;border-radius:10px;border:1px solid #9C93B8"><p class="cap">Light</p></div></div>` : '';
const planned = [
  ['UX-THEME-3', 'Splash + onboarding', 1],
  ['UX-THEME-8', 'Transactions list', 2], ['UX-THEME-9', 'Add expense', 3], ['UX-THEME-10', 'Budget plan', 4], ['UX-THEME-13', 'Master page (Categories)', 5],
];
out('index.html', shell({
  title: 'Spenticals Theme Designs',
  body: `<div class="doc">
  <h1>Spenticals light theme + theme toggle</h1>
  <p class="lead">Design set UX-THEME-1..13 (designer: UI/UX). Each page is shown in dark (shipped, unchanged) and light, side by side. Sources: <code>roles.js</code> (values), <code>contrast.js</code> (ratios), <code>build.js</code> (generates these files). Run <code>node design/theme/build.js</code> after editing <code>roles.js</code>.</p>
  <ul>
    <li><a href="tokens.md">tokens.md</a> - role table, pairs and ratios, findings</li>
    <li><a href="notes.md">notes.md</a> - rationale, layout/states/accessibility notes, open questions</li>
  </ul>
  <h2>Delivered (In review)</h2>
  <h3><a href="ux-theme-1-tokens.html">UX-THEME-1 Tokens and palette sheet</a></h3>${shotPair('ux1-dark.png', 'ux1-light.png')}
  <h3><a href="ux-theme-2-toggle.html">UX-THEME-2 Theme toggle (Appearance row + bottom sheet)</a></h3>${shotPair('ux2-dark.png', 'ux2-light.png')}
  <h3><a href="ux-theme-4-auth.html">UX-THEME-4 Register / Login (lockout, offline, errors)</a> <span class="badge">v1 In review</span></h3>${shotPair('ux4-dark.png', 'ux4-light.png')}
  <h3><a href="ux-theme-7-home.html">UX-THEME-7 Home (default, over budget, empty, 1200 px)</a> <span class="badge">v1 In review</span></h3>${shotPair('ux7-dark.png', 'ux7-light.png')}
  <h3><a href="ux-theme-11-profile.html">UX-THEME-11 Profile</a> <span class="badge">v1 In review</span> &middot; <a href="ux-theme-12-edit-profile.html">UX-THEME-12 Edit-profile dialog</a> <span class="badge">v1 In review</span> &middot; <a href="ux-theme-5-otp.html">UX-THEME-5 OTP</a> <span class="badge">v1 In review</span> &middot; <a href="ux-theme-6-forgot.html">UX-THEME-6 Forgot/Reset</a> <span class="badge">v1 In review</span></h3>${shotPair('ux11-dark.png', 'ux11-light.png')}${shotPair('ux5-dark.png', 'ux5-light.png')}
  <h3><a href="ux-theme-3-onboarding.html">UX-THEME-3 Splash + onboarding</a> &middot; <a href="ux-theme-8-transactions.html">UX-THEME-8 Transactions</a> &middot; <a href="ux-theme-9-add-expense.html">UX-THEME-9 Add expense</a> &middot; <a href="ux-theme-10-budget-plan.html">UX-THEME-10 Budget plan</a> &middot; <a href="ux-theme-13-master-categories.html">UX-THEME-13 Master page (Categories)</a> <span class="badge">v1 In review</span></h3>${shotPair('ux3-dark.png', 'ux3-light.png')}${shotPair('ux9-dark.png', 'ux9-light.png')}
  <p>Also: UX-THEME-1 v1.1 (dark a11y column) is in <a href="ux-theme-1-tokens.html#v11">ux-theme-1-tokens.html#v11</a>.</p>
  <h2>All 13 designs submitted</h2><p>Remaining work: CTO review rounds and v1.x changes.</p>
</div>`,
}));

// ---------- tokens.md ----------
const pad = (n) => n.toFixed(2);
function worst(theme, role) {
  const rs = res[theme].filter((r) => r.fgRole === role);
  if (!rs.length) return null;
  const w = rs.reduce((a, b) => (a.ratio / a.min < b.ratio / b.min ? a : b));
  return w;
}
const bgOnly = {
  background: 'bg of text pairs (page/gradient)', backgroundGradientStart: 'bg: all text roles (gradStart)', backgroundGradientEnd: 'bg: all text roles (gradEnd)',
  surface: 'bg: all text roles (page)', surfaceHigh: 'bg: all text roles (raised)', card: 'bg: all text roles (card)', cardHigh: 'bg: text on selected/pressed', field: 'bg: placeholder/input text',
  border: 'decorative (not a 3:1 boundary)', accent: 'fill/tint only', scrim: 'n/a (overlay)', shadow: 'n/a (elevation)', brandContainer: 'bg: summaryCard text', brandContainerBorder: 'decorative',
  warningContainer: 'bg: banner text', brandDeep: 'onBrand on brandDeep',
};
let md = `# UX-THEME-1: Tokens (v1, In review)

Generated by \`node design/theme/build.js\` from \`roles.js\` + \`contrast.js\`. Do not edit by hand; edit \`roles.js\` and rebuild. Mockups: \`ux-theme-1-tokens.html\`.

- Dark column = today's values in \`frontend/lib/core/theme/app_colors.dart\` (pixel-identical). Light column = designed.
- Brand hexes unchanged: #6C2EFA, #0F0A1E, #F59E0B, #A78BFA. "derived" = a shade derived from a brand hue for light-theme text/graphics (not a brand change). Roles marked **new** are additions to the CTO's list, justified below.
- CSS variable name == role name == \`BmColors\` field name.

## Method (reproduce with \`node design/theme/contrast.js\`)

- L = 0.2126 R + 0.7152 G + 0.0722 B with linearised sRGB (c = ((s+0.055)/1.055)^2.4, s = channel/255, s > 0.03928; else s/12.92). Ratio = (L_lighter + 0.05) / (L_darker + 0.05).
- Alpha colours are composited (source-over, in sRGB, as Flutter paints) over the REAL background stack before measuring. Stacks: **page** = surface; **card** = surface + card; **cardHigh** = surface + cardHigh; **raised** = surfaceHigh; **field** = surface + field; **fieldOnCard** = surface + card + field; **gradStart** = backgroundGradientStart; **X@18% over card** = surface + card + role at 18 % alpha; **summary** = surface + brandContainer.
- Thresholds: text 4.5; large text 3.0; UI boundary / meaningful graphic / focus ring 3.0. Light: ${res.light.length} pairs, ${res.light.filter((r) => !r.pass).length} failures. Dark: ${res.dark.length} pairs, ${res.dark.filter((r) => !r.pass).length} below threshold (findings D-1..D-6, existing colours, not changed).

## Role table

| Role | Dark (today) | Dark a11y v1.1 | Light | Derived (light) | Used for | Worst pair as foreground: dark / light (ratio vs min) |
|------|------|------|-------|-----------------|----------|---------------------------------------------------------|
`;
for (const [n, d, l, der, use] of roles) {
  const wd = worst('dark', n), wl = worst('light', n);
  const cell = (w) => (w ? `${pad(w.ratio)} (${w.min}) on ${w.bgLabel}${w.pass ? '' : ' FINDING'}` : bgOnly[n] || '-');
  md += `| \`${n}\`${use.startsWith('NEW ROLE') ? ' **new**' : ''} | \`${d}\` | ${darkA11yOverrides[n] ? '**`' + darkA11yOverrides[n] + '`**' : '= today'} | \`${l}\` | ${der ? 'derived' : 'no'} | ${use.replace(/^NEW ROLE \(proposed\): /, '').replace(/\|/g, '/')} | ${cell(wd)} / ${cell(wl)} |\n`;
}
md += `
New roles and why: **focusRing** (brand is 2.6-3.1:1 on dark surfaces so keyboard focus needs its own colour; dark has no custom ring today); **warningContainer / onWarningContainer** (offline banner is raw #3B2F0B / #FDE68A today); **brandContainer / brandContainerBorder** (Home summary card is brand at 30 % / 40 % alpha; light needs 8 % / 24 % of the same hex or the caption fails AA). \`chartPalette\` remains reserved.

OWNER DECISION PENDING (default: keep brand hex, add derived shades): light \`amber\` fill = derived #C2620A (brand #F59E0B is 2.0:1 on the page) and light \`accentText\` = derived #5B21D9 (lavender #A78BFA is 2.7:1 on white). Brand hexes themselves are untouched.

## Elevation and shadows

| Layer | Dark | Light |
|-------|------|-------|
| web body / letterbox | \`background\` | \`background\` |
| page | \`surface\` | \`surface\` |
| BmCard | \`card\` veil + \`border\`, no shadow | opaque \`card\` + \`border\` + shadow 0 2 12 \`shadow\` |
| Raised (nav, sheet, dialog) | \`surfaceHigh\` | \`surfaceHigh\` (white) + shadow 0 -8 24 \`shadow\` for sheets |
| Modal barrier | \`scrim\` | \`scrim\` |

Gradients: hero (BmScreen gradient) = \`backgroundGradientStart\` to \`backgroundGradientEnd\` at stop 0.62, top-left to bottom-right. Header gradients (Home, Profile) = \`backgroundGradientStart\` to \`surface\`.

## Toggle states and persistence (as decided in THEME_DESIGN_DECISIONS.md, not redesigned)

- Modes: \`system\` (default), \`light\`, \`dark\`. First launch follows the device; web follows \`prefers-color-scheme\` live.
- Control: Profile > Preferences > **Appearance** row (value: System default / Light / Dark) opening a bottom sheet with three radio rows; applies instantly, animated 250 ms easeInOut (0 ms with reduce-motion), persists. Selected = radio fill + check + border + heavier title (not colour alone). No app-bar sun/moon icon.
- Persistence: \`shared_preferences\`, key \`spenticals.themeMode\` = \`system|light|dark\`; read before \`runApp\`; failure falls back to \`system\` silently; sign-out does not reset it. Web: inline script sets body background (\`background\` hex) + \`theme-color\` + \`color-scheme\` before Flutter starts: dark #0F0A1E, light #F4F0FF.
- Save failure (design addition, see notes Q3): inline alert in the sheet; the theme still applies for the session.

## Dark a11y v1.1 (CTO-approved D-1..D-5; D-7 proposed)

Only two role values change (\`borderStrong\`, \`textTertiary\`); the rest are usage rules. Brand hexes untouched. Ships as a separate frontend commit after v1.1 approval; the light implementation does not wait.

1. **D-1** \`borderStrong\` dark = white 38 % (input, OTP box, outlined button, radio ring boundaries); \`border\` stays 12 % for decorative hairlines.
2. **D-2** BmBottomNav active label + icon = \`accentText\` (dark #A78BFA, light #5B21D9) instead of brand.
3. **D-3** focused text-field border = \`focusRing\`, 2 px (dark #A78BFA, light #5B21D9).
4. **D-4** pill text = \`dangerText\` / \`successText\` / \`amberText\` in both themes.
5. **D-5** dark \`textTertiary\` = white **58 %** (CTO approved 55 %: that leaves the worst case, the summary card over the gradient start, at 4.48:1; 58 % gives 4.83:1 or better on every surface; please confirm).
6. **D-7 (new, proposed)** accent pill in dark: label = \`textPrimary\`, icon stays \`accentText\`. Today 3.99:1 on card (3.44 cardHigh, 3.86 summary); proposed 10.85:1. Light unchanged. Alternative needing a new role: derived text #C4B5FD (5.1:1+).
7. **D-6** rule only: brand is a fill with \`onBrand\` text in dark, never text or a lone icon.

Before / after (computed):

${V.baMd()}
v1.1 re-run: ${res.darkA11y.length} pairs, ${res.darkA11y.filter((r) => !r.pass).length} failures. Full v1.1 pair list below.

## Findings in the existing dark theme (reported, NOT changed)

| ID | Finding | Ratio | Proposed fix (needs approval; changes dark pixels) |
|----|---------|-------|------|
| D-1 | Input/OTP/outlined boundary = \`border\` (12 % white) | 1.40-1.46:1 vs 3:1 | dark \`borderStrong\` = rgba(255,255,255,0.38) (min alpha 0.34-0.35) |
| D-2 | BmBottomNav active label + icon = brand #6C2EFA on #251840 (10 px text) | 2.66:1 vs 4.5 | active = \`accentText\` (6.0:1) |
| D-3 | Focused field border = brand 1.2 px on the field fill | 2.25:1 vs 3 | use \`accentText\` as focused border in dark |
| D-4 | BmPill(danger) / BmPill(success) paint text in the fill colour | 3.23 / 4.40:1 vs 4.5 | text = \`dangerText\` 6.40 / \`successText\` 7.32 (light already does this); accent pill text 3.99:1 on its tint |
| D-5 | textTertiary (45 % white) on cards, selected rows, fields on cards, nav; also 3.97:1 on the purple gradient start | 3.58-4.33:1 (4.46 on page) | white alpha 0.58 (min 0.55 for fieldOnCard) |
| D-6 | brand #6C2EFA used as text/lone icon on dark surfaces | 2.0-2.9:1 | rule: in dark use \`accentText\`/\`accent\` for coloured text and icons |

## Contrast pairs: LIGHT (all must pass)

| Foreground | Background (composited) | Ratio | Min | Result | Where |
|------------|-------------------------|-------|-----|--------|-------|
`;
for (const r of res.light) md += `| \`${r.fgRole}\` ${r.fgHex} | ${r.bgLabel} ${r.bgHex} | ${pad(r.ratio)} | ${r.min} | ${r.pass ? 'PASS' : 'FAIL'} | [${r.group}] ${r.note} |\n`;
md += `
## Contrast pairs: DARK (today's values)

| Foreground | Background (composited) | Ratio | Min | Result | Where |
|------------|-------------------------|-------|-----|--------|-------|
`;
for (const r of res.dark) md += `| \`${r.fgRole}\` ${r.fgHex} | ${r.bgLabel} ${r.bgHex} | ${pad(r.ratio)} | ${r.min} | ${r.pass ? 'PASS' : 'FINDING'} | [${r.group}] ${r.note} |\n`;
md += `
## Contrast pairs: DARK A11Y v1.1 (all must pass)

| Foreground | Background (composited) | Ratio | Min | Result | Where |
|------------|-------------------------|-------|-----|--------|-------|
`;
for (const r of res.darkA11y) md += `| \`${r.fgRole}\` ${r.fgHex} | ${r.bgLabel} ${r.bgHex} | ${pad(r.ratio)} | ${r.min} | ${r.pass ? 'PASS' : 'FAIL'} | [${r.group}] ${r.note} |\n`;
md += `
## Raw colours in the code and their role

| Raw value today | Where | Role |
|-----------------|-------|------|
| #2A0F6E | BmScreen gradient, Home/Profile header gradient | backgroundGradientStart |
| #FCD34D (x10), 0x99FCD34D, 0x33F59E0B | warning icons/text | amberText (alpha fills derive from amber) |
| #FCA5A5 (x9) | danger button label, Change Password icon | dangerText |
| #6EE7B7 (x5) | Biometric tile icon, success text | successText |
| #3B2F0B, #FDE68A | offline banner | warningContainer, onWarningContainer (new) |
| brand @30 % / @40 % | Home summary card | brandContainer, brandContainerBorder (new) |
| white @10 % / @12 % | step indicator off, progress track | field / border |
| black @22 % | MasterToggle track | field |
| Colors.white on brand | button/FAB/selected/switch thumb | onBrand |
| #93C5FD (x4), #3B82F6, #EC4899, #8B5CF6, #06B6D4, #64748B | category / chart colours | chartPalette (reserved); light variants proposed with UX-THEME-8/10/13 |
`;
md += require('./src/v12').md;
out('tokens.md', md);
console.log('built: index.html ux-theme-1-tokens.html ux-theme-2-toggle.html tokens.md');
