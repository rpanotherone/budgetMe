'use strict';
// UX-THEME-7: Home (default, over budget, empty), 390 px and 1200 px wide, both themes.
const { shell, ic, nav } = require('./lib');

const tone = { danger: ['danger', 'dangerText', 'gDanger'], success: ['success', 'successText', 'gSuccess'], accent: ['accentText', 'accentText', 'gAccent'] };
const catRow = ({ icon, t, name, amount, cap, pct, last }) => `<div class="crow ${last ? 'last' : ''}">
  <span class="ci" style="--c:var(--${tone[t][0]});--g:var(--${tone[t][2]})">${ic(icon)}</span>
  <div class="cm"><div class="cn">${name}</div><div class="cbar"><i style="width:${pct}%;background:var(--${tone[t][0]})"></i></div></div>
  <div class="cr"><div class="ca">${amount}</div><div class="cc" style="color:var(--${tone[t][1]})">${cap}</div></div></div>`;
const txRow = ({ icon, t, title, sub, amount }) => `<div class="trow"><span class="ci" style="--c:var(--${tone[t][0]});--g:var(--${tone[t][2]})">${ic(icon)}</span><div class="cm"><div class="cn">${title}</div><div class="caption">${sub}</div></div><b style="color:var(--${tone[t][1]});font-size:calc(var(--ts)*14px);font-weight:900">${amount}</b></div>`;

function summary(state) {
  if (state === 'over') {
    return `<div class="summary"><div style="display:flex;gap:8px;align-items:flex-start"><div style="flex:1"><div class="caption">October 2026 Budget</div>
      <div class="amt">₹66,800 <span class="of">/ ₹60,000</span></div></div><span class="pill danger">${ic('error')}111% used</span></div>
      <div class="prog" style="margin-top:12px" role="progressbar" aria-valuenow="111" aria-valuemin="0" aria-valuemax="100" aria-label="111% of budget used, over budget"><i class="danger" style="width:100%"></i></div>
      <div style="display:flex;justify-content:space-between;margin-top:8px"><span class="caption">Spent: ₹66,800</span><span class="caption" style="color:var(--dangerText);font-weight:800">Over by: ₹6,800</span></div></div>`;
  }
  if (state === 'empty') {
    return `<div class="summary"><div style="display:flex;gap:8px;align-items:flex-start"><div style="flex:1"><div class="caption">October 2026 Budget</div>
      <div class="amt">₹0 <span class="of">/ ₹60,000</span></div></div><span class="pill accent">${ic('info')}0% used</span></div>
      <div class="prog" style="margin-top:12px" role="progressbar" aria-valuenow="0" aria-valuemin="0" aria-valuemax="100" aria-label="0% of budget used"><i style="width:0%"></i></div>
      <div style="display:flex;justify-content:space-between;margin-top:8px"><span class="caption">Spent: ₹0</span><span class="caption">Left: ₹60,000</span></div></div>`;
  }
  return `<div class="summary"><div style="display:flex;gap:8px;align-items:flex-start"><div style="flex:1"><div class="caption">October 2026 Budget</div>
    <div class="amt">₹42,800 <span class="of">/ ₹60,000</span></div></div><span class="pill amber">${ic('info')}71% used</span></div>
    <div class="prog" style="margin-top:12px" role="progressbar" aria-valuenow="71" aria-valuemin="0" aria-valuemax="100" aria-label="71% of budget used"><i style="width:71%"></i></div>
    <div style="display:flex;justify-content:space-between;margin-top:8px"><span class="caption">Spent: ₹42,800</span><span class="caption">Left: ₹17,200</span></div></div>`;
}

function body(state) {
  const empty = state === 'empty';
  return `<div class="insight" role="note">${ic('sparkle')}<div><div class="it">AI Insight</div><div class="ib">${state === 'over' ? 'You have crossed this month’s budget by ₹6,800. Dining and Shopping drove most of it.' : empty ? 'Add a few expenses and Spenticals will start spotting patterns for you.' : 'Dining spend is 40% above last month. At this rate you may overshoot by ₹2,100.'}</div></div></div>
  <div class="sh"><span>Top Categories</span><a href="#">See all</a></div>
  ${empty ? `<div class="bm-card empty">${ic('receipt')}<div class="t-sec">No spending yet</div><div class="caption">Your top categories appear here once you add expenses.</div></div>` : `<div class="bm-card" style="padding:4px 12px">
    ${catRow({ icon: 'restaurant', t: 'danger', name: 'Dining', amount: '₹9,200', cap: '92% of ₹10k', pct: 92 })}
    ${catRow({ icon: 'cart', t: 'success', name: 'Groceries', amount: '₹6,500', cap: '65% of ₹10k', pct: 65 })}
    ${catRow({ icon: 'car', t: 'accent', name: 'Transport', amount: '₹4,800', cap: '48% of ₹10k', pct: 48, last: true })}</div>`}
  <div class="sh"><span>Recent Transactions</span><a href="#">See all</a></div>
  ${empty ? `<div class="bm-card empty">${ic('receipt')}<div class="t-sec">No transactions yet</div><div class="caption">Add your first expense to see it here.</div><button class="bm-btn secondary inline" style="margin-top:12px">Add expense</button></div>` : `<div class="bm-card" style="padding:4px 12px">
    ${txRow({ icon: 'restaurant', t: 'danger', title: 'Pizza Palace', sub: 'Dining | Today 7:30 PM', amount: '-₹680' })}
    ${txRow({ icon: 'work', t: 'success', title: 'Salary Credit', sub: 'Income | Oct 1', amount: '+₹85,000' })}
    ${txRow({ icon: 'cart', t: 'danger', title: 'Reliance Fresh', sub: 'Groceries | Oct 12', amount: '-₹1,240' })}</div>`}
  <div style="height:84px"></div>`;
}

// the app column. offset scrolls the body (header is fixed in the app: Column(header, Expanded(scroll)))
function column(theme, { state = 'default', offset = 0, ts = 1, h = 844, wide = false } = {}) {
  const empty = state === 'empty';
  const scrolls = ts > 1.3; // v1.1 (FE-045): above 1.3x the header scrolls with the content
  const hdrHtml = `  <div class="hdr">
    <div style="display:flex;align-items:center;gap:10px">
      <div style="flex:1"><div class="caption">Good morning,</div><div style="font-size:calc(var(--ts)*18px);font-weight:800;color:var(--textPrimary)">Priya Sharma</div></div>
      <button class="chipc" aria-label="Notifications, 3 unread"><i>${ic('bell')}</i><span class="dot"></span></button>
      <div class="ring"><span>PS</span></div>
    </div>
    <div style="margin-top:18px">${summary(state)}</div>
    <div class="stats3 ${ts >= 1.5 ? 'stack' : ''}">
      <div class="bm-card stat"><div class="caption">Income</div><div class="v success">${empty ? '₹0' : '₹85,000'}</div></div>
      <div class="bm-card stat"><div class="caption">Expense</div><div class="v danger">${empty ? '₹0' : state === 'over' ? '₹66,800' : '₹42,800'}</div></div>
      <div class="bm-card stat"><div class="caption">Savings</div><div class="v accent">${empty ? '₹0' : state === 'over' ? '₹18,200' : '₹42,200'}</div></div>
    </div>
  </div>`;
  return `<div class="hcol ${wide ? 'inwide' : 'frame'} anim" ${wide ? '' : `data-theme="${theme}"`} style="--ts:${ts};height:${h}px">
  ${scrolls ? '' : hdrHtml}
  <div class="scrollarea ${scrolls ? 'hs' : ''}"><div class="inner" style="transform:translateY(-${offset}px)">${scrolls ? hdrHtml + `<div style="padding:0 16px">${body(state)}</div>` : body(state)}</div></div>
  <button class="fab" aria-label="Add expense">${ic('add')}</button>
  ${nav(0)}
</div>`;
}

const CSS = `
.hcol { display: flex; flex-direction: column; position: relative; overflow: hidden; background: var(--surface); color: var(--textPrimary); font-size: calc(var(--ts) * 14px); }
.hcol.frame { }
.hcol .hdr { flex: none; }
.hcol .scrollarea { flex: 1; overflow: hidden; padding: 0 16px; }
.hcol .inner { padding-top: 16px; display: block; }
.hcol .summary > div:first-child { flex-wrap: wrap; }
.stats3.stack { grid-template-columns: 1fr; }
.hcol .scrollarea.hs { padding: 0; }
.stats3 { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin-top: 12px; }
.stat { text-align: center; padding: 12px 10px; }
.amt { font-size: calc(var(--ts) * 24px); font-weight: 900; color: var(--textPrimary); margin-top: 4px; }
.amt .of { font-size: calc(var(--ts) * 13px); font-weight: 500; color: var(--textTertiary); }
.insight { display: flex; gap: 12px; padding: 14px; border-radius: var(--r-md); background: color-mix(in srgb, var(--amber) 12%, transparent); border: 1px solid color-mix(in srgb, var(--amber) 25%, transparent); margin-bottom: 8px; }
.insight svg { width: 24px; height: 24px; color: var(--amberText); flex: none; }
.insight .it { font-size: calc(var(--ts) * 12px); font-weight: 900; color: var(--amberText); }
.insight .ib { font-size: calc(var(--ts) * 12px); line-height: 1.45; color: var(--textSecondary); margin-top: 3px; }
.sh { display: flex; justify-content: space-between; align-items: center; margin: 8px 0; min-height: 48px; }
.sh span { font-size: calc(var(--ts) * 15px); font-weight: 800; color: var(--textPrimary); }
.sh a { color: var(--accentText); font-size: calc(var(--ts) * 12px); font-weight: 700; text-decoration: none; min-height: 48px; display: inline-flex; align-items: center; padding: 0 8px; }
.crow, .trow { display: flex; align-items: center; gap: 12px; padding: 11px 0; border-bottom: 1px solid var(--border); }
.crow.last, .trow:last-child { border-bottom: 0; }
.ci { width: 34px; height: 34px; border-radius: var(--r-xs); display: grid; place-items: center; background: color-mix(in srgb, var(--c) 18%, transparent); color: var(--g, var(--c)); flex: none; }
.ci svg { width: 19px; height: 19px; }
.cm { flex: 1; min-width: 0; } .cn { font-size: calc(var(--ts) * 13px); font-weight: 700; color: var(--textPrimary); }
.cbar { height: 4px; border-radius: 99px; background: var(--field); margin-top: 6px; overflow: hidden; } .cbar i { display: block; height: 100%; border-radius: 99px; }
.cr { text-align: right; } .ca { font-size: calc(var(--ts) * 13px); font-weight: 800; color: var(--textPrimary); } .cc { font-size: calc(var(--ts) * 11px); font-weight: 700; margin-top: 2px; }
.bm-card.empty { display: grid; justify-items: center; text-align: center; gap: 4px; padding: 24px 16px; }
.bm-card.empty svg { width: 40px; height: 40px; color: var(--textTertiary); margin-bottom: 4px; }
.fab { position: absolute; right: 16px; bottom: 84px; width: 56px; height: 56px; border-radius: 50%; border: 0; background: var(--brand); color: var(--onBrand); display: grid; place-items: center; box-shadow: 0 6px 16px color-mix(in srgb, var(--brand) 40%, transparent), 0 2px 6px rgba(0,0,0,.25); cursor: pointer; z-index: 2; }
.fab svg { width: 28px; height: 28px; }
.fab:focus-visible { outline: 2px solid var(--focusRing); outline-offset: 3px; }
.chipc { border: 0; background: transparent; padding: 0; }
.wideframe.home { position: relative; width: min(1200px, 100%); height: 760px; background: var(--background); display: flex; justify-content: center; }
.wideframe.home .wcol { width: 560px; max-width: 100%; height: 100%; position: relative; border-left: 1px solid var(--border); border-right: 1px solid var(--border); background: var(--surface); }
.hcol.inwide { width: 100%; height: 100%; border-radius: 0; }
.wideframe.home .note { position: absolute; left: 16px; top: 16px; font-size: 11px; color: var(--textTertiary); max-width: 200px; line-height: 1.4; }
.redline td:first-child { white-space: nowrap; }
`;

function build() {
  const pair = (fn, cap = '') => `<div class="pair">${['dark', 'light'].map((t) => `<div>${fn(t)}<p class="cap">${t === 'dark' ? 'Dark' : 'Light'} ${cap}</p></div>`).join('')}</div>`;
  const wide = (t) => `<div class="wideframe home anim" data-theme="${t}"><div class="note">Outside the column: <code>background</code></div><div class="wcol">${column(t, { wide: true, h: 760 })}</div></div>`;
  const page = `<div class="doc">
  <nav class="top"><a href="index.html">Index</a> <a href="ux-theme-1-tokens.html">UX-THEME-1</a> <a href="ux-theme-4-auth.html">UX-THEME-4</a> <a href="notes-ux-theme-7.md">notes</a></nav>
  <h1>UX-THEME-7: Home <span class="badge">v1 - In review</span></h1>
  <p class="lead">Fixed header (greeting, notification, avatar ring, budget summary card, three stat cards) over a scrolling body (AI insight, Top Categories, Recent Transactions) with the Add-expense FAB floating above the bottom nav (<code>HomePage</code>). Light = counterpart of dark with the approved roles. The header gradient runs <code>backgroundGradientStart</code> to <code>surface</code>. Amounts use the rupee sign and Indian grouping (the build currently prints "Rs"). Dark frames show today's dark values.</p>
  <h2>1. Default, top of page</h2>${pair((t) => column(t), '(390 x 844)')}
  <h2>2. Scrolled to the end (FAB over the bottom spacer, nothing hidden)</h2>${pair((t) => column(t, { offset: 330 }), '(scrolled)')}
  <h2>3. Over budget</h2><p>Summary pill becomes the <code>danger</code> pill with an error icon and the label "111% used"; the bar is full in <code>danger</code>; "Over by: ₹6,800" in <code>dangerText</code>. State is carried by text and icon, not colour alone. <code>role=progressbar</code> label states "over budget".</p>${pair((t) => column(t, { state: 'over' }), '(over budget)')}
  <h2>4. Empty (new account, no transactions)</h2>${pair((t) => column(t, { state: 'empty' }), '(empty)')}
  <h2>5. Wide screen, 1200 px: the 560 px column in both themes</h2>
  <p>Confirms <code>BmLayout.maxContentWidth = 560</code>: the column is centred, the header gradient, FAB and bottom nav live inside it (FAB 16 px from the column's right edge, nav exactly the column width), and the area outside is <code>background</code> with a 1 px <code>border</code> on each column edge. At 1200 the column leaves 320 px each side; at 561-1024 px the same rule applies; at 560 and below the column is the full width (no side borders). 560 is approved as the value (matches 1024 and 1200 balance; larger values make the stat cards and amounts float apart).</p>
  <div class="pair one"><div>${wide('dark')}<p class="cap" style="max-width:none">Dark, 1200 x 760</p></div><div>${wide('light')}<p class="cap" style="max-width:none">Light, 1200 x 760</p></div></div>
  <h2>6. Large text (1.3)</h2>${pair((t) => column(t, { ts: 1.3, h: 900, offset: 0 }), '(text scale 1.3)')}
  <h2 id="v11">7. v1.1: large text, header scrolls (FE-045, CTO-approved)</h2>
  <p>Up to 1.3x the header is fixed as shown above. <b>Above 1.3x the header scrolls with the content</b> (it moves into the scroll body, so the list keeps the full screen). At 1.5x and above the three stat cards stack to one per row (value 14 x scale would not fit three across). No global text-scale clamp: everything wraps or scrolls up to 2.0x; the FAB and the bottom nav stay fixed (nav labels wrap to two lines, targets stay 48 dp). Frames: 1.5x top, 2.0x top, 2.0x scrolled.</p>
  ${pair((t) => column(t, { ts: 1.5, h: 900 }), '1.5x, top')}
  ${pair((t) => column(t, { ts: 2, h: 900 }), '2.0x, top')}
  ${pair((t) => column(t, { ts: 2, h: 900, offset: 700 }), '2.0x, scrolled')}
  <h2>8. Entry points (FE-042)</h2>
  <p>The notification bell in the header (48 x 48, semantics "Notifications, 3 unread") opens the Notifications page. See <a href="notes-ux-theme-7.md">notes-ux-theme-7.md</a> and UX-THEME-11 for the Profile "Sync status" row.</p>
  <h2>9. Redlines and roles</h2>
  <div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Header</td><td>gradient <code>backgroundGradientStart</code> to <code>surface</code> (135 deg); padding 20 / 16 + status bar / 20 / 16; greeting caption 12 <code>textTertiary</code>, name 18/800 <code>textPrimary</code></td></tr>
  <tr><td>Bell</td><td>48 x 48 target, 36 circle <code>card</code> + 1 px <code>border</code>, icon <code>textSecondary</code>; unread dot 9 px <code>danger</code> with a 1.5 px <code>surface</code> ring; semantics "Notifications, N unread"</td></tr>
  <tr><td>Avatar ring</td><td>40 px, 2 px gradient <code>brand</code> to <code>amber</code> (light amber is the derived #C2620A), inner <code>surface</code>, initials 12/900 <code>textPrimary</code></td></tr>
  <tr><td>Summary card</td><td><code>brandContainer</code> + 1 px <code>brandContainerBorder</code>, radius 16, padding 16; amount 24/900 <code>textPrimary</code>, "/ total" 13 <code>textTertiary</code>; bar 7 px: fill <code>amber</code> (&lt;100 %) or <code>danger</code> (&gt;=100 %) on <code>border</code> track; captions 12 <code>textTertiary</code>; pill per state (amber, danger, accent)</td></tr>
  <tr><td>Stat cards</td><td><code>BmCard</code> padding 12 x 10: caption 12 <code>textTertiary</code>, value 14/900 in <code>successText</code> / <code>dangerText</code> / <code>accentText</code></td></tr>
  <tr><td>AI insight</td><td>fill <code>amber</code> 12 %, 1 px <code>amber</code> 25 %, radius 12, padding 14; icon 24 + title 12/900 <code>amberText</code>; body 12 <code>textSecondary</code>. (amberText 6.0-7.0:1, textSecondary 6.8:1+ on the tint, both themes)</td></tr>
  <tr><td>Section header</td><td>15/800 <code>textPrimary</code>; "See all" 12/700 <code>accentText</code>, 48 px high target</td></tr>
  <tr><td>Category row</td><td>icon tile 34 (radius 8, 18 % tint of the row colour, icon 19), name 13/700, bar 4 px on <code>field</code>, amount 13/800, caption 11/700 in the row's *Text role; row colours: <code>danger</code>, <code>success</code>, <code>accentText</code> (lavender is a graphic here, so the text-capable role is used in both themes); divider <code>border</code></td></tr>
  <tr><td>Transaction row</td><td>same tile; title 13/700, subtitle 12 <code>textTertiary</code>, amount 14/900 <code>successText</code> (+) / <code>dangerText</code> (-); sign character and colour both carry income vs expense</td></tr>
  <tr><td>FAB</td><td>56 circle, <code>brand</code>, icon <code>onBrand</code> 28, 16 from the right, 12 above the nav; shadow 0 6 16 brand 40 % (+ Material default); focus ring <code>focusRing</code>; semantics "Add expense"</td></tr>
  <tr><td>Bottom nav</td><td>as UX-THEME-1: <code>surfaceHigh</code>, 1 px <code>border</code>; active <code>brand</code> today (dark v1.1: <code>accentText</code>; light brand 6.2:1), inactive <code>textTertiary</code></td></tr>
  <tr><td>Empty cards</td><td><code>BmCard</code> centred, icon 40 <code>textTertiary</code>, title 14/700, caption 12, secondary button "Add expense" (48 high)</td></tr>
  </tbody></table></div>
</div>`;
  return shell({ title: 'Spenticals Home', body: page, extraCss: CSS });
}
module.exports = { build };
