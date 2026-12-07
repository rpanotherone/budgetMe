'use strict';
// UX-THEME-3 Splash + onboarding, UX-THEME-8 Transactions list.
const { shell, ic, nav } = require('./lib');
const A = require('./auth');
const B = require('./batch2');
const { pair, topnav } = B;

const CSS = B.CSS + `
.ob { display: flex; flex-direction: column; min-height: 780px; padding: 20px; background: linear-gradient(135deg, var(--backgroundGradientStart), var(--backgroundGradientEnd) 62%); }
.ob .top { display: flex; align-items: center; } .ob .skip { margin-left: auto; min-height: 48px; padding: 0 12px; color: var(--textSecondary); font-size: calc(var(--ts) * 13px); font-weight: 700; background: none; border: 0; }
.ob .mid { flex: 1; display: flex; flex-direction: column; justify-content: center; padding: 16px 0; }
.ob .ico { width: 64px; height: 64px; border-radius: 18px; display: grid; place-items: center; background: color-mix(in srgb, var(--c) 18%, transparent); border: 1px solid color-mix(in srgb, var(--c) 38%, transparent); color: var(--g); }
.ob .ico svg { width: 34px; height: 34px; }
.ob h2 { margin: 18px 0 0; white-space: pre-line; } .ob .bd { margin: 10px 0 22px; }
.dots { display: flex; gap: 6px; margin-bottom: 24px; } .dots i { display: block; width: 8px; height: 8px; border-radius: 99px; background: var(--textPrimary); opacity: .2; } .dots i.on { width: 22px; opacity: 1; background: var(--dotOn); }
[data-theme="dark"] { --dotOn: var(--brand); } [data-theme="darkA11y"], [data-theme="light"] { --dotOn: var(--accentText); }
.spl { min-height: 640px; display: grid; place-items: center; background: linear-gradient(135deg, var(--backgroundGradientStart), var(--backgroundGradientEnd) 62%); text-align: center; padding: 24px; }
.spl .wm { font-size: calc(var(--ts) * 28px); font-weight: 800; color: var(--textPrimary); margin-top: 14px; } .spl .me { color: var(--logoMe); }
.ring3 { width: 28px; height: 28px; border-radius: 50%; border: 3px solid var(--field); border-top-color: var(--accentText); margin: 28px auto 12px; animation: spin 1s linear infinite; }
@media (prefers-reduced-motion: reduce) { .ring3 { animation: none; } }
.ob .pill { }
.pill.neutral { background: var(--field); color: var(--textSecondary); }
.txh { display: flex; align-items: center; gap: 12px; padding: 12px 16px; border-bottom: 1px solid var(--border); background: var(--surface); }
.txh .t { flex: 1; font-size: calc(var(--ts) * 15px); font-weight: 800; }
.iconb { width: 48px; height: 48px; margin: -6px -8px; display: grid; place-items: center; color: var(--textSecondary); background: none; border: 0; border-radius: 50%; } .iconb svg { width: 24px; height: 24px; }
.srch { margin: 12px 16px 0; display: flex; gap: 10px; align-items: center; min-height: 48px; padding: 0 14px; border-radius: var(--r-md); background: var(--field); border: 1px solid var(--borderStrong); color: var(--textTertiary); font-size: calc(var(--ts) * 12px); }
.srch svg { width: 18px; height: 18px; } .srch.f { color: var(--textPrimary); font-size: calc(var(--ts) * 14px); }
.chips { display: flex; gap: 8px; padding: 6px 16px; overflow: hidden; flex-wrap: wrap; }
.chip { position: relative; display: inline-flex; align-items: center; gap: 4px; min-height: 32px; padding: 0 12px; border-radius: 99px; font-size: calc(var(--ts) * 12px); font-weight: 700; box-sizing: border-box; border: 1.5px solid transparent; }
.chip::after { content: ""; position: absolute; inset: -8px 0; } /* 48 dp hit area */
.chip svg { width: 14px; height: 14px; }
.chip.accent { background: color-mix(in srgb, var(--accent) 18%, transparent); color: var(--accentText); }
.chip.success { background: color-mix(in srgb, var(--success) 18%, transparent); color: var(--successText); }
.chip.danger { background: color-mix(in srgb, var(--danger) 18%, transparent); color: var(--dangerText); }
.chip.neutral { background: var(--field); color: var(--textSecondary); }
.chip.sel { border-color: var(--accentText); }
.tstats { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; padding: 8px 16px 0; }
.dl { padding: 14px 16px 4px; color: var(--textTertiary); font-size: calc(var(--ts) * 11px); font-weight: 800; text-transform: uppercase; }
.txr { display: flex; align-items: center; gap: 12px; padding: 11px 12px; min-height: 64px; border-bottom: 1px solid var(--border); } .txr:last-child { border-bottom: 0; }
.txr .rt { text-align: right; } .txr .am { font-size: calc(var(--ts) * 14px); font-weight: 900; } .txr .mt { display: inline-flex; gap: 3px; align-items: center; font-size: calc(var(--ts) * 11px); color: var(--textTertiary); } .txr .mt svg { width: 12px; height: 12px; }
.sk { background: var(--field); border-radius: 6px; } .sk.a { animation: pulse 1.4s ease-in-out infinite; } @keyframes pulse { 50% { opacity: .5; } } @media (prefers-reduced-motion: reduce) { .sk.a { animation: none; } }
.stateblk { display: grid; justify-items: center; text-align: center; gap: 6px; padding: 40px 24px; } .stateblk svg { width: 48px; height: 48px; color: var(--textTertiary); }
.fabp { position: absolute; right: 16px; bottom: 76px; width: 56px; height: 56px; border-radius: 50%; border: 0; background: var(--brand); color: var(--onBrand); display: grid; place-items: center; box-shadow: 0 6px 16px color-mix(in srgb, var(--brand) 40%, transparent), 0 2px 6px rgba(0,0,0,.25); } .fabp svg { width: 28px; height: 28px; }
`;

// ---- UX-3 ----
const SL = [
  { title: 'Plan smarter,\nspend better', body: 'Track budgets, investments, and group expenses all in one place. Works offline too.', icon: 'pie', c: 'accentText', g: 'gAccent', pills: [['Group plans', 'accent', 'groups'], ['Works offline', 'success', 'wifioff'], ['AI insights', 'amber', 'sparkle'], ['Smart alerts', 'danger', 'bell']] },
  { title: 'Every rupee\nhas a place', body: 'Create budgets, map categories, and record spending with the same structure your family or business uses.', icon: 'wallet', c: 'amber', g: 'gAmber', pills: [['Budget alerts', 'amber', 'bell'], ['Category rules', 'accent', 'tree'], ['Reports', 'success', 'chart']] },
  { title: 'Works offline,\nsyncs safely', body: 'Capture expenses anywhere, queue changes per device, and sync back with conflict-aware versioning.', icon: 'wifioff', c: 'success', g: 'gSuccess', pills: [['Offline queue', 'accent', 'sync'], ['Secure sync', 'success', 'lock'], ['Family groups', 'amber', 'groups']] },
];
function slide(theme, i, { ts = 1, bare = false } = {}) {
  const s = SL[i]; const last = i === 2;
  return `<div class="${bare ? 'obw' : 'frame'} anim" ${bare ? '' : `data-theme="${theme}"`} style="--ts:${ts}"><div class="ob">
  <div class="top">${A.logo}<button class="skip">Skip</button></div>
  <div class="mid"><div class="ico" style="--c:var(--${s.c});--g:var(--${s.g})">${ic(s.icon)}</div><h2 class="t-title">${s.title}</h2><p class="body bd">${s.body}</p>
  <div style="display:flex;flex-wrap:wrap;gap:8px">${s.pills.map(([l, c, k]) => `<span class="pill ${c}">${ic(k)}${l}</span>`).join('')}</div></div>
  <div class="dots" role="img" aria-label="Page ${i + 1} of 3">${[0, 1, 2].map((k) => `<i class="${k === i ? 'on' : ''}"></i>`).join('')}</div>
  <button class="bm-btn primary">${last ? 'Get Started' : 'Next'} ${ic(last ? 'back' : 'chev').replace('<svg', '<svg style="' + (last ? 'transform:rotate(180deg)' : '') + '"')}</button>
  <button class="bm-btn ghost" style="margin-top:8px">I already have an account</button></div></div>`;
}
const splash = (theme, slow) => `<div class="frame anim" data-theme="${theme}"><div class="spl"><div><svg width="72" height="72" viewBox="0 0 64 64" fill="none" aria-hidden="true"><rect width="64" height="64" rx="16" fill="#6C2EFA"/><path d="M12 46 L12 30 Q12 26 16 24 L24 20 Q26 19 26 21 L26 46" fill="#A78BFA" opacity="0.5"/><path d="M26 46 L26 22 Q26 18 30 18 L32 18 Q36 18 36 22 L36 46" fill="#A78BFA" opacity="0.75"/><path d="M36 46 L36 14 Q36 10 40 10 L44 10 Q48 10 48 14 L48 46" fill="#fff"/><line x1="8" y1="46" x2="52" y2="46" stroke="#fff" stroke-width="2.5" stroke-linecap="round"/><path d="M40 6 L48 6 L48 14" fill="none" stroke="#F59E0B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><circle cx="40" cy="6" r="2.5" fill="#F59E0B"/></svg>
  <div class="wm"><span>Spent</span><span class="me">icals</span></div><div class="ring3" role="progressbar" aria-label="Restoring your session"></div><div class="caption" role="status">${slow ? 'Taking longer than usual. Still trying...' : 'Restoring your session...'}</div></div></div></div>`;
function build3() {
  const wide = (t) => `<div class="wideframe p anim" data-theme="${t}" style="height:780px"><div class="wcol" style="background:none">${slide(t, 0, { bare: true })}</div></div>`;
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-4-auth.html">UX-THEME-4</a> <a href="notes-ux-theme-3.md">notes</a>')}
  <h1>UX-THEME-3: Splash + onboarding <span class="badge">v1 - In review</span></h1>
  <p class="lead">Splash (startup gate while the session is restored) and the three onboarding slides on the brand gradient hero (<code>BmScreen(gradient: true)</code>: <code>backgroundGradientStart</code> to <code>backgroundGradientEnd</code> at stop 0.62). Roles only. Text scale: slides scroll vertically when they do not fit (FE-045); the layout is a column with flexible spacers, so nothing is clipped up to 2.0x.</p>
  <h2>1. Splash</h2><p>Today the splash is a bare "Spenticals" text and a spinner on the default scaffold. Proposal: the same gradient hero as onboarding, logo mark 72 px (asset, unchanged), wordmark 28/800 ("Me" lavender in dark, brand #6C2EFA in light), a 28 px ring spinner (<code>accentText</code> arc on <code>field</code>), caption "Restoring your session..." (<code>textTertiary</code>, live region). After about 8 s the caption changes to "Taking longer than usual. Still trying...". No page flash between splash and the first screen in either theme (the splash background equals the first onboarding/auth gradient).</p>
  ${pair((t) => splash(t, false), 'splash')}${pair((t) => splash(t, true), 'slow')}
  <h2>2. Onboarding, slides 1 to 3</h2><p>Step indicator = three dots; the active dot is 22 px wide (shape differs, not colour alone) in <code>accentText</code> (today it is <code>brand</code>, which is only about 2:1 on the dark gradient, finding D-9, so the dot moves to accentText in light and dark a11y v1.1). Icon tile: 64 px, radius 18, tint 18 % / border 38 % of the slide colour; icon colours are graphic roles (<code>accentText</code>, <code>amber</code>, <code>success</code>). Pills use the pill rules (text = *Text roles). Primary "Next" / "Get Started" and ghost "I already have an account" (48 high). Skip: 48 high, <code>textSecondary</code>.</p>
  ${[0, 1, 2].map((i) => pair((t) => slide(t, i), 'slide ' + (i + 1))).join('')}
  <h2>3. Large text and wide</h2>${pair((t) => slide(t, 0, { ts: 1.3 }), 'text 1.3 (scrolls)')}
  <div class="pair one">${['dark', 'light'].map((t) => `<div>${wide(t)}<p class="cap" style="max-width:none">${t} 1024 (560 px column over the gradient)</p></div>`).join('')}</div>
  <h2>4. Redlines</h2><div class="scroll"><table class="t"><tbody>
  <tr><td>Header row</td><td><code>BmLogo</code> left, Skip right (48 high), padding 20</td></tr>
  <tr><td>Title</td><td>24/800 <code>textPrimary</code> (2 lines, line break kept), body 14 <code>textSecondary</code> 1.5; spacing 18 / 10 / 22</td></tr>
  <tr><td>Dots</td><td>8 x 8, active 22 x 8; inactive <code>textPrimary</code> 20 %, active <code>accentText</code>; 6 apart; semantics "Page n of 3"; swipe or Next</td></tr>
  <tr><td>Contrast</td><td>pill text and icon glyphs over the gradient start are in tokens.md (Onboarding group), light and dark a11y pass</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals Splash and Onboarding', body, extraCss: CSS });
}

// ---- UX-8 ----
const GM = { danger: 'gDanger', success: 'gSuccess' };
const txr = (i, t, title, cat, catc, time, amt, meta, metaIcon) => `<div class="txr"><span class="ci" style="--c:var(--${t});--g:var(--${GM[t]})">${ic(i)}</span><div class="cm"><div class="cn">${title}</div><div style="display:flex;gap:6px;align-items:center;margin-top:4px;flex-wrap:wrap"><span class="pill ${catc}" style="padding:2px 8px">${cat}</span><span class="caption">${time}</span></div></div><div class="rt"><div class="am" style="color:var(--${t === 'success' ? 'successText' : 'dangerText'})">${amt}</div>${meta ? `<div class="mt">${metaIcon ? ic(metaIcon) : ''}${meta}</div>` : ''}</div></div>`;
function txPage(theme, { state = 'list', ts = 1, h = 0 } = {}) {
  const list = state === 'list';
  const filtered = state === 'noresult';
  const content = list ? `<div class="dl">Today</div><div class="bm-card flush" style="margin:0 16px">${txr('restaurant', 'danger', 'Pizza Palace', 'Dining', 'danger', '7:30 PM', '-₹680', 'Receipt', 'camera')}</div>
    <div class="dl">Yesterday</div><div class="bm-card flush" style="margin:0 16px">${txr('cart', 'danger', 'Big Basket', 'Grocery', 'success', '6:10 PM', '-₹2,340', 'Recurring', 'refresh')}${txr('bulb', 'danger', 'BESCOM Bill', 'Utilities', 'accent', '9:00 AM', '-₹1,800', '', '')}${txr('work', 'success', 'Salary Credit', 'Income', 'success', 'Oct 1', '+₹85,00' + '0', 'Verified', 'check')}</div>`
    : state === 'empty' ? `<div class="stateblk">${ic('receipt')}<div class="t-sec">No transactions yet</div><div class="caption">Add your first expense to see it here.</div><button class="bm-btn primary inline" style="margin-top:12px">Add expense</button></div>`
    : filtered ? `<div class="stateblk">${ic('search')}<div class="t-sec">No matches for “pizza”</div><div class="caption">Try a different word or clear the filters.</div><button class="bm-btn secondary inline" style="margin-top:12px">Clear filters</button></div>`
    : state === 'loading' ? `<div class="dl">&nbsp;</div><div class="bm-card flush" style="margin:0 16px" aria-busy="true" aria-label="Loading transactions">${[0, 1, 2, 3].map(() => `<div class="txr"><span class="sk a" style="width:34px;height:34px;border-radius:8px"></span><div class="cm"><div class="sk a" style="height:12px;width:55%"></div><div class="sk a" style="height:10px;width:35%;margin-top:8px"></div></div><div class="sk a" style="height:12px;width:56px"></div></div>`).join('')}</div>`
    : `<div class="stateblk">${ic('cloudoff')}<div class="t-sec">Couldn't load transactions</div><div class="caption">Check your connection and try again. Your data is safe.</div><button class="bm-btn secondary inline" style="margin-top:12px">Retry</button></div>`;
  const sel = filtered ? '' : '';
  return `<div class="frame anim" data-theme="${theme}" style="--ts:${ts};${h ? `height:${h}px;` : ''}position:relative;display:flex;flex-direction:column;overflow:hidden">
  <div class="txh"><span class="t">Transactions</span><button class="iconb" aria-label="Export">${ic('download')}</button><button class="iconb" aria-label="Search">${ic('search')}</button></div>
  <div class="srch ${filtered ? 'f' : ''}">${ic('search')}<span>${filtered ? 'pizza' : 'Search transactions...'}</span></div>
  <div class="chips"><span class="chip accent sel" aria-pressed="true">${ic('check')}All</span><span class="chip neutral">Expense</span><span class="chip success">Income</span><span class="chip danger">Dining</span><span class="chip accent">October</span></div>
  ${state === 'list' ? `<div class="tstats"><div class="bm-card stat"><div class="caption">Total out</div><div class="v danger">₹42,800</div></div><div class="bm-card stat"><div class="caption">Total in</div><div class="v success">₹85,000</div></div><div class="bm-card stat"><div class="caption">Entries</div><div class="v accent">24</div></div></div>` : ''}
  <div style="flex:1;overflow:hidden">${content}</div>
  <button class="fabp" aria-label="Add expense">${ic('add')}</button>${nav(2)}</div>`;
}
function build8() {
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-7-home.html">UX-THEME-7</a> <a href="ux-theme-9-add-expense.html">UX-THEME-9</a> <a href="notes-ux-theme-8.md">notes</a>')}
  <h1>UX-THEME-8: Transactions list <span class="badge">v1 - In review</span></h1>
  <p class="lead">Header (title, export, search), search field, filter chips, totals row, date-grouped transaction cards, FAB, bottom nav (Txns active). Income vs expense is carried by the sign (+ / -), the colour (<code>successText</code> / <code>dangerText</code>) and the row icon tile, never colour alone. Roles only. Dark frames show today's dark values. Text scale: rows wrap (title, category pill and time on separate lines) and the page scrolls; totals stack at 1.5x and above (FE-045).</p>
  <h2>1. Populated</h2>${pair((t) => txPage(t, { h: 844 }), '844 px tall')}
  <h2>2. Empty, no results, loading, error</h2>
  ${pair((t) => txPage(t, { state: 'empty', h: 640 }), 'empty')}${pair((t) => txPage(t, { state: 'noresult', h: 640 }), 'search with no results')}${pair((t) => txPage(t, { state: 'loading', h: 640 }), 'loading skeleton')}${pair((t) => txPage(t, { state: 'error', h: 640 }), 'error')}
  <h2>3. Large text (1.3)</h2>${pair((t) => txPage(t, { ts: 1.3, h: 900 }), 'text scale 1.3')}
  <h2>4. Redlines</h2><div class="scroll"><table class="t"><tbody>
  <tr><td>Header</td><td>title 15/800 <code>textPrimary</code>; Export and Search icon buttons 48 x 48 (icon 24 <code>textSecondary</code>); bottom border <code>border</code></td></tr>
  <tr><td>Search</td><td>field 48 high, <code>field</code> fill, 1 px <code>borderStrong</code>, hint 12 <code>textTertiary</code>; typed text 14 <code>textPrimary</code></td></tr>
  <tr><td>Filter chips</td><td>visual 32 px high pill (same tints as <code>BmPill</code>), 48 dp hit area (8 px invisible padding); <b>selected</b> = 1.5 px <code>accentText</code> ring + check icon (today the selected chip is only tinted); All = accent, Expense neutral (<code>field</code> + <code>textSecondary</code>), Income success, Dining danger, month accent; semantics toggle button, "Income filter, selected"</td></tr>
  <tr><td>Totals</td><td>three <code>BmCard</code> stats: caption 12 <code>textTertiary</code>, value 14/900 <code>dangerText</code> / <code>successText</code> / <code>accentText</code></td></tr>
  <tr><td>Date label</td><td>11/800 uppercase <code>textTertiary</code>, 14 above</td></tr>
  <tr><td>Row</td><td>min height 64; tile 34 (tint 18 %, icon 19 in the row's graphic role <code>danger</code> / <code>success</code>); title 13/700; category <code>BmPill</code> + time caption; amount 14/900 *Text role with sign; meta (Receipt, Recurring, Verified) 11 <code>textTertiary</code> with 12 px icon; divider <code>border</code>; whole row is a 48 dp+ tap target (opens detail, later module)</td></tr>
  <tr><td>States</td><td>empty / no results / error: 48 px icon <code>textTertiary</code>, title 14/700, caption 12, one action button (48 high); skeleton: <code>field</code> blocks, 1.4 s pulse (static with reduce-motion), <code>aria-busy</code></td></tr>
  <tr><td>Currency</td><td>₹ with Indian grouping (build prints "Rs")</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals Transactions', body, extraCss: CSS });
}
module.exports = { build3, build8, CSS };
