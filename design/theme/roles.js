'use strict';
// Single source of truth for the Spenticals theme roles (UX-THEME-1).
// Colours are '#RRGGBB' or 'rgba(r,g,b,a)'. Dark column == frontend/lib/core/theme/app_colors.dart today.
// derived = true : light value is a darker/lighter shade derived from a brand hue (NOT a brand hex).
const roles = [
  // [name, dark, light, derivedInLight, usage]
  ['background', '#0F0A1E', '#F4F0FF', false, 'Scaffold colour behind everything (scaffoldBackgroundColor), web body / theme-color. Light: lavender tint from the brand sheet (tile.light #F4F0FF).'],
  ['backgroundGradientStart', '#2A0F6E', '#E4DAFF', true, 'Top-left gradient stop of BmScreen(gradient) and of the Home/Profile header gradients (today raw Color(0xFF2A0F6E)). Light: soft lavender wash.'],
  ['backgroundGradientEnd', '#0F0A1E', '#F4F0FF', false, 'Bottom-right gradient stop of BmScreen(gradient) at stop 0.62. Header gradients end on `surface`.'],
  ['surface', '#1A1030', '#F8F6FF', false, 'Page base of most pages (Scaffold backgroundColor in Home, Profile, Master pages; BmScreen base).'],
  ['surfaceHigh', '#251840', '#FFFFFF', false, 'Raised surfaces: BmBottomNav, dialogs, bottom sheets. Light: the only surface that is pure white; never a page background.'],
  ['card', 'rgba(255,255,255,0.08)', '#FFFFFF', false, 'BmCard fill, profile stats strip, avatar chips. Dark = 8% white veil over surface; light = opaque white + border + shadow.'],
  ['cardHigh', 'rgba(255,255,255,0.13)', '#EFE9FF', false, 'Raised / selected / pressed card state, selected radio row. Light: the brand-light #EEE8FF family from the phase-1 assets.'],
  ['field', 'rgba(255,255,255,0.10)', '#ECE7FA', false, 'Text-field fill (InputDecorationTheme.fillColor), empty OTP box, inset tracks.'],
  ['border', 'rgba(255,255,255,0.12)', '#E2DBF3', false, 'Decorative hairlines: card outline, list dividers, nav top border. NOT an input boundary (see borderStrong).'],
  ['borderStrong', 'rgba(255,255,255,0.12)', '#837CA0', true, 'Boundaries that identify a control: input outline, OTP box, outlined button, radio circle, unselected switch. 3:1 required. Dark value = today (pixel-identical) and FAILS 3:1 (finding D-1).'],
  ['textPrimary', '#FFFFFF', '#0F0A1E', false, 'Titles, amounts, strong body text, input text. Light = brand midnight, not pure black.'],
  ['textSecondary', 'rgba(255,255,255,0.70)', '#4A4466', true, 'Body text, labels, secondary-button text, icons next to text.'],
  ['textTertiary', 'rgba(255,255,255,0.45)', '#59527A', true, 'Captions, hints, placeholders, inactive nav, section labels (10-12 px, so 4.5:1 is required).'],
  ['onBrand', '#FFFFFF', '#FFFFFF', false, 'Text/icons on brand and brandDeep fills (primary button, FAB, selected segment, step circles).'],
  ['brand', '#6C2EFA', '#6C2EFA', false, 'BRAND (fixed). Primary fills, FAB, active nav icon, focused-field border, selected radio. Not body text in dark (3.1:1).'],
  ['brandDeep', '#4F46E5', '#4F46E5', false, 'BRAND secondary (fixed, AppColors.brandDeep). Gradient / pressed-primary companion.'],
  ['accent', '#A78BFA', '#A78BFA', false, 'BRAND lavender (fixed). Fill/graphic only in light (icon tiles, tints, chart). Text use goes through accentText.'],
  ['accentText', '#A78BFA', '#5B21D9', true, 'Lavender usable as TEXT / icon: active step label, pill text, links. Light = derived violet.'],
  ['amber', '#F59E0B', '#C2620A', true, 'Amber as FILL / graphic: progress bar, icons, OTP active border, pill-tint base. Dark = brand amber; light = derived (brand amber is 2.0:1 on the page).'],
  ['amberText', '#FCD34D', '#92400E', true, 'Amber as TEXT: warning banner, over-budget label, pill text. Dark = #FCD34D (already used raw in 10 places); light = derived.'],
  ['success', '#10B981', '#059669', true, 'Green fill / graphic: income icon, switch track, pill-tint base. Light = derived (10B981 is 2.4:1).'],
  ['successText', '#6EE7B7', '#065F46', true, 'Green as TEXT: income amounts, Verified pill. Dark = #6EE7B7 (already raw in 5 places).'],
  ['danger', '#EF4444', '#EF4444', false, 'Red fill / graphic: error borders, danger-button tint base, notification dot. Same hex in both themes (3.2:1 or better on every light surface).'],
  ['dangerText', '#FCA5A5', '#A31B1B', true, 'Red as TEXT: error messages, expense amounts, Sign Out label. Dark = #FCA5A5 (already raw in 9 places).'],
  ['scrim', 'rgba(0,0,0,0.54)', 'rgba(15,10,30,0.48)', false, 'Modal barrier behind dialogs and bottom sheets (dark = Material default black54).'],
  ['shadow', 'rgba(0,0,0,0)', 'rgba(46,20,110,0.12)', false, 'Elevation shadow of BmCard / raised surfaces. Dark has no card shadow today (alpha 0 = pixel-identical); light uses a purple-tinted shadow.'],
  ['focusRing', '#A78BFA', '#5B21D9', true, 'NEW ROLE (proposed): 2 px keyboard-focus ring with 2 px offset on buttons, tiles, radios, nav items (web/desktop). Needed because brand is only 2.6-3.1:1 on dark surfaces. Dark has no custom focus ring today, so nothing existing changes.'],
  ['warningContainer', '#3B2F0B', '#FEF3C7', true, 'NEW ROLE (proposed): offline / warning banner fill (today raw Color(0xFF3B2F0B) in register_page; sync_status uses amber 20%). Needed so the banner has a role instead of an inline colour.'],
  ['onWarningContainer', '#FDE68A', '#78350F', true, 'NEW ROLE (proposed): text on warningContainer (today raw Color(0xFFFDE68A)). The banner border and icon use amberText.'],
  ['chartBlue', '#93C5FD', '#1D4ED8', true, 'NEW ROLE (proposed): first member of the reserved chartPalette: blue category/chart colour (Utilities, Reports, info icon). Dark = #93C5FD already used raw in 4 places; light = derived (blue-300 is 1.8:1 on white).'],
  ['brandContainer', 'rgba(108,46,250,0.30)', 'rgba(108,46,250,0.08)', false, 'NEW ROLE (proposed): Home budget-summary card fill (today brand at 30 %). Light needs a much weaker tint: brand 30 % under dark text fails AA for the caption. Same brand hex, different alpha.'],
  ['brandContainerBorder', 'rgba(108,46,250,0.40)', 'rgba(108,46,250,0.24)', false, 'NEW ROLE (proposed): outline of the summary card (today brand at 40 %). Decorative.'],
];

function parse(c) {
  if (c[0] === '#') {
    return { r: parseInt(c.slice(1, 3), 16), g: parseInt(c.slice(3, 5), 16), b: parseInt(c.slice(5, 7), 16), a: 1 };
  }
  const m = c.match(/rgba?\(([^)]+)\)/)[1].split(',').map(Number);
  return { r: m[0], g: m[1], b: m[2], a: m[3] === undefined ? 1 : m[3] };
}
// dark a11y v1.1 (CTO-approved D-1..D-5): only these roles differ from today's dark values. Everything else is a usage rule (see tokens.md).
// NOTE: textTertiary is 0.58, not the CTO's 0.55: at 0.55 the worst case (summary card over the gradient start) is 4.48:1; 0.58 gives >= 4.83 everywhere.
const darkA11yOverrides = { borderStrong: 'rgba(255,255,255,0.38)', textTertiary: 'rgba(255,255,255,0.58)' };
const T = { dark: {}, light: {}, darkA11y: {} };
for (const [n, d, l] of roles) { T.dark[n] = parse(d); T.light[n] = parse(l); T.darkA11y[n] = parse(darkA11yOverrides[n] || d); }
module.exports = { roles, T, parse, darkA11yOverrides };
