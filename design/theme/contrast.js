'use strict';
// WCAG 2.2 contrast checker for the Spenticals theme roles.   Usage:  node design/theme/contrast.js [--md] [--quiet]
// Formula (WCAG 2.x):  L = 0.2126 R + 0.7152 G + 0.0722 B  with  c = ((s+0.055)/1.055)^2.4 (s = sRGB/255, s > 0.03928; else s/12.92)
//                      ratio = (L_light + 0.05) / (L_dark + 0.05)
// Alpha colours are composited (source-over, sRGB space - exactly what Flutter paints) over their REAL background stack first.
// Exit code 1 if any non-finding check fails its threshold.
const { roles, T } = require('./roles');

const lin = (s) => { s /= 255; return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4); };
const lum = (c) => 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
const over = (fg, bg) => ({ r: fg.r * fg.a + bg.r * (1 - fg.a), g: fg.g * fg.a + bg.g * (1 - fg.a), b: fg.b * fg.a + bg.b * (1 - fg.a), a: 1 });
const ratio = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
const hex = (c) => '#' + [c.r, c.g, c.b].map((v) => Math.round(v).toString(16).padStart(2, '0')).join('').toUpperCase();
const flat = (stack) => stack.reduce((under, layer) => over(layer, under));

// A layer is a role name or {role, a} (role colour at an extra alpha, e.g. a pill tint).
function layers(theme, names) {
  return names.map((n) => {
    if (typeof n === 'string') return T[theme][n];
    return { ...T[theme][n.role], a: T[theme][n.role].a * n.a };
  });
}
const STACKS = {
  background: ['background'],
  page: ['surface'],
  raised: ['surfaceHigh'],
  card: ['surface', 'card'],
  cardHigh: ['surface', 'cardHigh'],
  field: ['surface', 'field'],
  fieldOnCard: ['surface', 'card', 'field'],
  gradStart: ['backgroundGradientStart'],
  gradEnd: ['backgroundGradientEnd'],
  warn: ['surface', 'warningContainer'],
  fieldOnRaised: ['surfaceHigh', 'field'],
  summary: ['surface', 'brandContainer'],
  summaryOnGrad: ['backgroundGradientStart', 'brandContainer'],
  dangerBtn: ['surface', { role: 'danger', a: 0.12 }],
  insight: ['surface', { role: 'amber', a: 0.12 }],
  pillAccentMid: ['backgroundGradientEnd', { role: 'backgroundGradientStart', a: 0.6 }, { role: 'accent', a: 0.18 }],
  pillAmberMid: ['backgroundGradientEnd', { role: 'backgroundGradientStart', a: 0.6 }, { role: 'amber', a: 0.18 }],
  pillSuccessMid: ['backgroundGradientEnd', { role: 'backgroundGradientStart', a: 0.6 }, { role: 'success', a: 0.18 }],
  pillDangerMid: ['backgroundGradientEnd', { role: 'backgroundGradientStart', a: 0.6 }, { role: 'danger', a: 0.18 }],
  chipSel: ['surface', 'card'],
  badgeBrand: ['surface', { role: 'brand', a: 0.2 }],
  badgeAmber: ['surface', { role: 'amber', a: 0.18 }],
  badgeSuccess: ['surface', { role: 'success', a: 0.18 }],
  insightOnGrad: ['backgroundGradientStart', { role: 'danger', a: 0.12 }],
  dangerBannerCard: ['surface', 'card', { role: 'danger', a: 0.12 }],
  cardHighOnRaised: ['surfaceHigh', 'cardHigh'],
};
const tint = (role, base) => [...STACKS[base], { role, a: 0.18 }];

// kind: 'text' = 4.5, 'large' = 3.0 (>= 18pt or 14pt bold), 'ui' = 3.0 (component boundary / meaningful graphic / focus ring)
const MIN = { text: 4.5, large: 3.0, ui: 3.0 };

function checks(theme) {
  const c = [];
  const add = (group, fg, bgName, kind, note, extra = {}) => c.push({ group, fg, bg: bgName, kind, note, ...extra });
  const textBgs = ['background', 'page', 'card', 'cardHigh', 'raised', 'field', 'fieldOnCard', 'gradStart', 'gradEnd'];
  const gradBgsLight = [];
  // 1. body text roles
  for (const b of textBgs) add('Text', 'textPrimary', b, 'text', 'titles, amounts, input text');
  for (const b of textBgs) add('Text', 'textSecondary', b, 'text', 'body, labels');
  for (const b of textBgs) add('Text', 'textTertiary', b, 'text', 'captions, hints, placeholders');
  // 2. on brand fills
  add('On brand', 'onBrand', null, 'text', 'primary button / FAB label', { bgStack: ['brand'], bgLabel: 'brand' });
  add('On brand', 'onBrand', null, 'text', 'on brandDeep', { bgStack: ['brandDeep'], bgLabel: 'brandDeep' });
  // 3. coloured text roles
  for (const r of ['accentText', 'amberText', 'successText', 'dangerText']) {
    for (const b of ['page', 'card', 'cardHigh', 'raised', 'gradStart']) add('Coloured text', r, b, 'text', 'derived text colour on surfaces');
  }
  // pill text on its own 18% tint (BmPill: tint of the fill colour, text = *Text role)
  const pillPairs = [['accentText', 'accent'], ['amberText', 'amber'], ['successText', 'success'], ['dangerText', 'danger']];
  for (const [t, f] of pillPairs) {
    for (const base of ['card', 'page']) {
      add('Pills', theme === 'darkA11y' && t === 'accentText' ? 'textPrimary' : t, null, 'text', `BmPill text on ${f} 18% tint over ${base}`, { bgStack: tint(f, base), bgLabel: `${f}@18% over ${base}` });
    }
  }
  // 4. graphics / icons / progress fills (3:1) against the surfaces they sit on
  for (const r of ['brand', 'amber', 'success', 'danger', 'chartBlue']) {
    if (theme === 'darkA11y' && r === 'brand') continue; // D-6 rule: brand is a fill with onBrand text in dark, never a lone graphic
    for (const b of ['page', 'card', 'cardHigh', 'raised']) add('Graphics', r, b, 'ui', 'meaningful icon / progress fill / switch track');
  }
  // 5. boundaries and focus
  for (const b of ['page', 'card', 'raised', 'field']) add('Boundaries', 'borderStrong', b, 'ui', 'input / OTP / radio boundary vs adjacent colour');
  for (const b of ['page', 'card', 'raised', 'field', 'cardHighOnRaised']) add('Focus', 'focusRing', b, 'ui', '2 px keyboard-focus ring');
  const fb = theme === 'darkA11y' ? 'focusRing' : 'brand';
  add('Focus', fb, 'field', 'ui', 'focused text-field border (' + fb + ') vs field fill');
  add('Focus', fb, 'page', 'ui', 'focused text-field border (' + fb + ') vs page');
  add('Focus', fb, 'fieldOnCard', 'ui', 'focused text-field border (' + fb + ') on a card');
  // warning banner (offline banner on Login/Register, sync status)
  add('Banner', 'onWarningContainer', null, 'text', 'banner message', { bgStack: ['surface', 'warningContainer'], bgLabel: 'warningContainer' });
  add('Banner', 'amberText', null, 'text', 'banner icon / Retry text / border (>=3 for border+icon)', { bgStack: ['surface', 'warningContainer'], bgLabel: 'warningContainer' });
  add('Banner', 'amberText', null, 'ui', 'banner border vs page', { bgStack: ['surface'], bgLabel: 'page' });
  // selection (radio ring / selected row) uses accentText; unselected radio ring uses textTertiary
  add('Selection', 'accentText', 'raised', 'ui', 'selected radio fill / selected-row border on sheet');
  add('Selection', 'accentText', 'cardHighOnRaised', 'ui', 'selected radio fill on the selected (cardHigh) row');
  add('Selection', 'textTertiary', 'raised', 'ui', 'unselected radio ring (2 px) on sheet');
  add('Selection', 'background', null, 'ui', 'check mark (background role) on the accentText radio fill', { bgStack: ['accentText'], bgLabel: 'accentText fill' });
  add('Selection', 'textPrimary', 'cardHighOnRaised', 'text', 'selected row title on cardHigh');
  add('Selection', 'textSecondary', 'cardHighOnRaised', 'text', 'sheet row description (textSecondary, NOT tertiary) on selected cardHigh row');
  add('Selection', 'textSecondary', 'raised', 'text', 'sheet row description on unselected row / sheet');
  add('Snackbar', 'background', null, 'text', 'SnackBar text (inverse): background role on textPrimary fill', { bgStack: ['textPrimary'], bgLabel: 'textPrimary fill' });
  // Home summary card (brand 30 % fill) and danger button (danger 12 % fill)
  for (const b of ['summary', 'summaryOnGrad']) {
    add('Summary card', 'textPrimary', b, 'text', 'amount on brand-30% summary card');
    add('Summary card', 'textSecondary', b, 'text', 'label on summary card');
    add('Summary card', 'textTertiary', b, 'text', '"/ Rs 60,000" caption on summary card');
  }
  // Home AI-insight banner (amber 12%), auth error banner (danger 12%), accent used as graphic (category bars)
  // onboarding: pills over the gradient (stop 0.4 = where the content sits), step dot over the gradient start
  const accLabel = theme === 'darkA11y' ? 'textPrimary' : 'accentText';
  add('Onboarding', accLabel, 'pillAccentMid', 'text', 'accent pill label over gradient' + (theme === 'dark' ? ' (dark today)' : ''));
  add('Onboarding', 'amberText', 'pillAmberMid', 'text', 'amber pill text over gradient');
  add('Onboarding', 'successText', 'pillSuccessMid', 'text', 'success pill text over gradient');
  add('Onboarding', 'dangerText', 'pillDangerMid', 'text', 'danger pill text over gradient');
  add('Onboarding', theme === 'dark' ? 'brand' : 'accentText', 'gradStart', 'ui', theme === 'dark' ? 'active step dot = brand (today, finding D-9)' : 'active step dot = accentText');
  // glyph on its own 18% tint: dark = graphic role (today), light = *Text role (graphic roles are only 2.1-2.9:1 on their own tint)
  const G = theme === 'light' ? { amber: 'amberText', success: 'successText', danger: 'dangerText', accent: 'accentText', blue: 'chartBlue' } : { amber: 'amber', success: 'success', danger: 'danger', accent: 'accentText', blue: 'chartBlue' };
  const TINT = { amber: 'amber', success: 'success', danger: 'danger', accent: 'accent', blue: 'chartBlue' };
  for (const tone of Object.keys(G)) {
    for (const base of ['card', 'page', 'mid']) {
      add('Glyphs', G[tone], null, 'ui', 'icon glyph (' + tone + ') on its 18% tile tint over ' + base, { bgStack: [...(base === 'card' ? ['surface', 'card'] : base === 'page' ? ['surface'] : ['backgroundGradientEnd', { role: 'backgroundGradientStart', a: 0.6 }]), { role: TINT[tone], a: 0.18 }], bgLabel: tone + '@18% over ' + base });
    }
  }
  add('Badges', 'accentText', 'badgeBrand', 'ui', 'OTP icon badge glyph on brand-20% tint (graphic)');
  add('Badges', 'amberText', 'badgeAmber', 'ui', 'forgot-password badge glyph');
  add('Badges', 'successText', 'badgeSuccess', 'ui', 'success badge glyph');
  add('Switch', 'success', 'card', 'ui', 'Biometric switch track (on) vs card');
  add('Switch', theme === 'darkA11y' ? 'background' : 'onBrand', null, 'ui', theme === 'darkA11y' ? 'D-8 v1.1: switch thumb = background role on success track' : 'switch thumb on success track (dark today: finding D-8)', { bgStack: ['success'], bgLabel: 'success track' });
  add('Switch', 'textTertiary', 'field', 'ui', 'switch thumb (off) on field track');
  add('Banners', 'amberText', 'insight', 'text', 'AI Insight title on amber-12% banner');
  add('Banners', 'textSecondary', 'insight', 'text', 'AI Insight body on amber-12% banner');
  add('Banners', 'dangerText', 'dangerBtn', 'text', 'auth error banner text on danger-12% over page');
  add('Banners', 'dangerText', 'dangerBannerCard', 'text', 'error banner on a card');
  add('Banners', 'dangerText', 'insightOnGrad', 'text', 'error banner over gradient start (worst case)');
  for (const b of ['page', 'card', 'cardHigh', 'raised']) add('Graphics', 'accentText', b, 'ui', 'lavender category bar / icon (accentText)');
  add('Buttons', 'dangerText', 'dangerBtn', 'text', 'BmButton danger label on danger-12% fill');
  add('Buttons', 'textSecondary', 'page', 'text', 'BmButton secondary/ghost label');
  // extra surfaces for the tertiary/secondary roles
  for (const b of ['warn', 'fieldOnRaised', 'cardHighOnRaised']) { add('Text', 'textTertiary', b, 'text', 'caption on ' + b); add('Text', 'textSecondary', b, 'text', 'body on ' + b); }
  // 6. nav and selection (brand used as label/icon colour today)
  const navFg = theme === 'darkA11y' ? 'accentText' : 'brand';
  add('Nav', navFg, 'raised', 'text', 'BmBottomNav ACTIVE label (10 px) in ' + navFg, {});
  add('Nav', 'textTertiary', 'raised', 'text', 'BmBottomNav INACTIVE label (10 px)', {});
  add('Nav', navFg, 'raised', 'ui', 'BmBottomNav active icon in ' + navFg, {});
  return c;
}

// Findings: pairs in TODAY's dark theme (raw usage in the code) that do not reach AA. Reported, never silently changed.
const DARK_TODAY = [
  { id: 'D-1', group: 'Boundaries', fg: 'border', bg: 'page', kind: 'ui', note: 'Input / OTP / outlined-button boundary today = `border` (12 % white) vs page' },
  { id: 'D-1', group: 'Boundaries', fg: 'border', bg: 'card', kind: 'ui', note: 'same, on a card' },
  { id: 'D-2', group: 'Nav', fg: 'brand', bg: 'raised', kind: 'text', note: 'BmBottomNav active label + icon use brand #6C2EFA on surfaceHigh (10 px text)' },
  { id: 'D-3', group: 'Focus', fg: 'brand', bg: 'field', kind: 'ui', note: 'Focused text-field border (brand 1.2 px) vs field fill over page' },
  { id: 'D-4', group: 'Pills', fgRole: 'danger', bgStack: tint('danger', 'card'), bgLabel: 'danger@18% over card', kind: 'text', note: 'BmPill(color: danger): text is `danger` #EF4444 on its 18 % tint (today). dangerText #FCA5A5 would pass' },
  { id: 'D-4', group: 'Pills', fgRole: 'success', bgStack: tint('success', 'card'), bgLabel: 'success@18% over card', kind: 'text', note: 'BmPill(color: success): text is `success` #10B981 on its 18 % tint (today). successText #6EE7B7 would pass' },
  { id: 'D-4', group: 'Pills', fgRole: 'amber', bgStack: tint('amber', 'card'), bgLabel: 'amber@18% over card', kind: 'text', note: 'BmPill(color: amber): text #F59E0B on its tint (today) passes' },
  { id: 'D-4', group: 'Pills', fgRole: 'dangerText', bgStack: tint('danger', 'card'), bgLabel: 'danger@18% over card', kind: 'text', note: 'PROPOSED dark pill text = dangerText #FCA5A5 (passes)' },
  { id: 'D-4', group: 'Pills', fgRole: 'successText', bgStack: tint('success', 'card'), bgLabel: 'success@18% over card', kind: 'text', note: 'PROPOSED dark pill text = successText #6EE7B7 (passes)' },
  { id: 'D-5', group: 'Text', fg: 'textTertiary', bg: 'card', kind: 'text', note: 'Caption / hint (45 % white) on BmCard' },
  { id: 'D-5', group: 'Text', fg: 'textTertiary', bg: 'cardHigh', kind: 'text', note: 'Caption on cardHigh / selected state' },
  { id: 'D-5', group: 'Text', fg: 'textTertiary', bg: 'fieldOnCard', kind: 'text', note: 'Placeholder on field inside a card' },
  { id: 'D-5', group: 'Text', fg: 'textTertiary', bg: 'raised', kind: 'text', note: 'Inactive nav label on surfaceHigh' },
  { id: 'D-6', group: 'Brand', fg: 'brand', bg: 'page', kind: 'text', note: 'brand #6C2EFA as text on page (do not use as text in dark)' },
  { id: 'D-6', group: 'Brand', fg: 'brand', bg: 'background', kind: 'ui', note: 'brand as UI fill vs midnight (3:1 needed)' },
];

function evalCheck(theme, k) {
  const bgStack = k.bgStack ? layers(theme, k.bgStack) : layers(theme, STACKS[k.bg]);
  const bg = flat(bgStack);
  const fgRole = k.fgRole || k.fg;
  const fg = over(T[theme][fgRole], bg);
  const r = ratio(fg, bg);
  const min = MIN[k.kind];
  return { ...k, fgRole, fgHex: hex(fg), bgHex: hex(bg), ratio: r, min, pass: r >= min, bgLabel: k.bgLabel || k.bg };
}

// Minimum alpha of a white veil (over the given stack) that reaches `min` against that stack. Used for the proposed dark fixes.
function minWhiteAlpha(theme, stackName, min) {
  const bg = flat(layers(theme, STACKS[stackName]));
  for (let a = 0.05; a <= 1.0001; a += 0.01) {
    const fg = over({ r: 255, g: 255, b: 255, a }, bg);
    if (ratio(fg, bg) >= min) return Math.round(a * 100) / 100;
  }
  return null;
}
function proposals() {
  return {
    borderStrong3on: ['page', 'card', 'raised', 'field'].map((b) => [b, minWhiteAlpha('dark', b, 3)]),
    textTertiary45on: ['page', 'card', 'cardHigh', 'raised', 'field', 'fieldOnCard', 'gradStart'].map((b) => [b, minWhiteAlpha('dark', b, 4.5)]),
  };
}
function run() {
  const out = { dark: [], light: [], darkA11y: [], findings: [] };
  for (const theme of ['dark', 'light', 'darkA11y']) {
    for (const k of checks(theme)) out[theme].push(evalCheck(theme, k));
  }
  for (const f of DARK_TODAY) out.findings.push(evalCheck('dark', f));
  return out;
}

if (require.main === module) {
  const res = run();
  const quiet = process.argv.includes('--quiet');
  let bad = 0;
  for (const theme of ['dark', 'light', 'darkA11y']) {
    console.log(`\n=== ${theme.toUpperCase()} ===`);
    for (const r of res[theme]) {
      const known = theme === 'dark' && !r.pass; // dark failures are reported as findings, not errors
      if (!r.pass && !known) bad++;
      if (!quiet || !r.pass) {
        console.log(`${r.pass ? 'PASS' : known ? 'FIND' : 'FAIL'}  ${r.ratio.toFixed(2).padStart(5)}:1 (min ${r.min})  ${r.fgRole.padEnd(14)} ${r.fgHex} on ${String(r.bgLabel).padEnd(26)} ${r.bgHex}  [${r.group}] ${r.note}`);
      }
    }
  }
  console.log('\n=== DARK-TODAY FINDINGS (raw usage in code) ===');
  for (const r of res.findings) console.log(`${r.pass ? 'pass' : 'FIND'} ${r.id}  ${r.ratio.toFixed(2).padStart(5)}:1 (min ${r.min})  ${r.fgRole} ${r.fgHex} on ${r.bgLabel} ${r.bgHex}  ${r.note}`);
  console.log('\n=== PROPOSED DARK FIXES: minimum white alpha reaching the threshold ===');
  console.log(JSON.stringify(proposals()));
  console.log(`\nLight-theme failures: ${res.light.filter((r) => !r.pass).length}`);
  if (bad) { console.error(`${bad} unexpected failure(s)`); process.exit(1); }
}
module.exports = { evalCheck, tint, proposals, minWhiteAlpha, run, ratio, over, flat, hex, lum, roles, T };
