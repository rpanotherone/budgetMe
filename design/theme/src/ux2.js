'use strict';
const { shell, ic, nav, C, roles } = require('./lib');
const { T } = require('../roles');

const OPTS = [
  { id: 'system', title: 'System default', desc: 'Matches your device setting' },
  { id: 'light', title: 'Light', desc: 'Always light' },
  { id: 'dark', title: 'Dark', desc: 'Always dark' },
];
const VALUE = { system: 'System default', light: 'Light', dark: 'Dark' };

const half = `<i class="mb"></i><i class="mb s"></i><i class="md"></i>`;
const preview = (id) => id === 'system'
  ? `<span class="pv" aria-hidden="true"><span class="h" data-theme="dark">${half}</span><span class="h r" data-theme="light">${half}</span></span>`
  : `<span class="pv" aria-hidden="true" data-theme="${id}"><span class="h f">${half}</span></span>`;

// state: '', 'hover', 'pressed', 'focus'
const option = (o, selected, state = '', n = 0) => `<div class="opt ${selected === o.id ? 'sel' : ''} ${state}" role="radio" aria-checked="${selected === o.id}" tabindex="${selected === o.id ? 0 : -1}" data-id="${o.id}" aria-label="${o.title}, ${o.desc}">
  ${preview(o.id)}<span class="tx"><b>${o.title}</b><span>${o.desc}</span></span><span class="rd">${selected === o.id ? ic('check') : ''}</span></div>`;

function sheet(selected, { states = {}, error = false, wide = false } = {}) {
  return `<div class="sheet ${wide ? 'wide' : ''}" role="dialog" aria-modal="true" aria-label="Appearance">
  <div class="grab" aria-hidden="true"></div>
  <div class="sh-head"><h3>Appearance</h3><button class="x ${states.close || ''}" aria-label="Close">${ic('close')}</button></div>
  <p class="sh-help">Choose how Spenticals looks. System default follows your device setting.</p>
  <div class="grp" role="radiogroup" aria-label="Appearance">${OPTS.map((o) => option(o, selected, states[o.id] || '')).join('')}</div>
  ${error ? `<div class="sh-err" role="alert">${ic('error')}<span>Couldn't save your choice. It's applied for now, but may reset the next time you open Spenticals.</span></div>` : ''}
</div>`;
}

function profileBody({ selected = 'system', rowState = '', ts = 1 } = {}) {
  return `<div class="statusbar"><b>9:41</b><span>5G &nbsp;86%</span></div>
  <div class="hdr" style="padding-top:12px;padding-bottom:18px">
    <div style="display:flex;justify-content:flex-end"><button class="bm-btn secondary inline" style="padding:8px 14px">Edit ${ic('edit')}</button></div>
    <div style="display:flex;flex-direction:column;align-items:center;gap:6px;margin-top:2px">
      <div class="ring big"><span>RP</span></div>
      <div style="font-size:calc(var(--ts)*20px);font-weight:800;color:var(--textPrimary)">Rahul Prajapati</div>
      <div class="caption" style="text-align:center">rahul.prajapati@example.com &nbsp;|&nbsp; +91 98765 43210</div>
      <div style="display:flex;gap:8px;margin-top:4px"><span class="pill accent">${ic('star')}Free</span><span class="pill success">${ic('check')}Verified</span></div>
    </div>
  </div>
  <div style="display:grid;grid-template-columns:repeat(3,1fr);background:var(--card);border-bottom:1px solid var(--border)">
    ${[['3', 'Plans'], ['2', 'Groups'], ['128', 'Transactions']].map(([v, l], i) => `<div style="padding:10px 4px;text-align:center;${i < 2 ? 'border-right:1px solid var(--border)' : ''}"><div style="font-size:calc(var(--ts)*18px);font-weight:900;color:var(--textPrimary)">${v}</div><div class="caption">${l}</div></div>`).join('')}
  </div>
  <div style="padding:16px;flex:1;overflow:hidden">
    <div class="sec-label">Preferences</div>
    <div class="bm-card flush">
      <button class="tile"><span class="ic accent">${ic('rupee')}</span><span class="tx"><span class="tt" style="display:block">Currency</span><span class="st" style="display:block">INR</span></span><span class="chev">${ic('chev')}</span></button>
      <button class="tile"><span class="ic success">${ic('bell')}</span><span class="tx"><span class="tt" style="display:block">Notifications</span><span class="st" style="display:block">Email, SMS, WhatsApp, Push</span></span><span class="chev">${ic('chev')}</span></button>
      <button class="tile"><span class="ic amber">${ic('globe')}</span><span class="tx"><span class="tt" style="display:block">Language</span><span class="st" style="display:block">en-IN</span></span><span class="chev">${ic('chev')}</span></button>
      <button class="tile appearance ${rowState}" aria-label="Appearance, ${VALUE[selected]}" data-open><span class="ic accent">${ic('appearance')}</span><span class="tx"><span class="tt" style="display:block">Appearance</span><span class="st" style="display:block" data-value>${VALUE[selected]}</span></span><span class="chev">${ic('chev')}</span></button>
    </div>
    <div class="sec-label" style="margin-top:18px">Security</div>
    <div class="bm-card flush">
      <button class="tile"><span class="ic danger">${ic('lock')}</span><span class="tx"><span class="tt" style="display:block">Change Password</span></span><span class="chev">${ic('chev')}</span></button>
    </div>
  </div>
  ${nav(3)}`;
}

function stage(theme, selected, { open = true, error = false, states = {}, rowState = '', ts = 1, cls = '' } = {}) {
  return `<div class="frame h-fixed anim ${cls}" data-theme="${theme}" style="--ts:${ts}">
  ${profileBody({ selected, rowState })}
  ${open ? `<div class="scrim"></div>${sheet(selected, { states, error })}` : ''}
</div>`;
}

function stateStrip(theme) {
  const t = (cls, label) => `<button class="tile ${cls}" ${cls === 'disabled' ? 'disabled' : ''}><span class="ic accent">${ic('appearance')}</span><span class="tx"><span class="tt" style="display:block">Appearance</span><span class="st" style="display:block">${label}</span></span><span class="chev">${ic('chev')}</span></button>`;
  return `<div class="frame anim" data-theme="${theme}" style="padding:16px">
  <div class="bm-card flush">${t('', 'default: System default')}${t('hover', 'hover (web/desktop)')}${t('pressed', 'pressed (ripple)')}${t('focus', 'keyboard focus (focusRing)')}</div></div>`;
}

function optionStates(theme) {
  return `<div class="frame anim" data-theme="${theme}" style="padding:16px;background:var(--surfaceHigh)">
  <div class="grp">
    ${option({ id: 'system', title: 'System default', desc: 'default, unselected' }, 'x')}
    ${option({ id: 'light', title: 'Light', desc: 'hover (web/desktop)' }, 'x', 'hover')}
    ${option({ id: 'dark', title: 'Dark', desc: 'pressed' }, 'x', 'pressed')}
    ${option({ id: 'light', title: 'Light', desc: 'keyboard focus' }, 'x', 'focus')}
    ${option({ id: 'dark', title: 'Dark', desc: 'selected (check + border + fill)' }, 'dark')}
    ${option({ id: 'dark', title: 'Dark', desc: 'selected + keyboard focus' }, 'dark', 'focus')}
  </div></div>`;
}

const profileFrame = (theme, selected, extra) => `<div class="frame h-fixed anim" data-theme="${theme}">${profileBody({ selected, ...extra })}</div>`;

function wideFrame(theme, selected) {
  return `<div class="wideframe anim" data-theme="${theme}">
  <div class="wcol frame-inner" style="--ts:1"><div class="fcol">${profileBody({ selected })}</div></div>
  <div class="scrim"></div>
  ${sheet(selected, { wide: true })}
</div>`;
}

function build() {
  const css = `
.sheet { position: absolute; left: 0; right: 0; bottom: 0; z-index: 3; background: var(--surfaceHigh); border-top: 1px solid var(--border); border-radius: var(--r-xl) var(--r-xl) 0 0;
  box-shadow: 0 -8px 24px var(--shadow); padding: 8px var(--s-xl) 24px; max-height: 92%; overflow: auto; }
.sheet.wide { left: 50%; right: auto; width: 480px; max-width: 100%; transform: translateX(-50%); }
.scrim { position: absolute; inset: 0; background: var(--scrim); z-index: 2; }
.grab { width: 36px; height: 4px; border-radius: 2px; background: var(--textTertiary); opacity: .55; margin: 0 auto 4px; }
.sh-head { display: flex; align-items: center; justify-content: space-between; min-height: 48px; }
.sh-head h3 { margin: 0; font-size: calc(var(--ts) * 18px); font-weight: 800; color: var(--textPrimary); }
.sh-head .x { width: 48px; height: 48px; margin-right: -12px; border: 0; background: transparent; color: var(--textSecondary); border-radius: 50%; display: grid; place-items: center; cursor: pointer; }
.sh-head .x svg { width: 24px; height: 24px; }
.sh-help { margin: 0 0 12px; color: var(--textSecondary); font-size: calc(var(--ts) * 13px); line-height: 1.45; }
.grp { display: grid; gap: 8px; }
.opt { display: flex; align-items: center; gap: 12px; min-height: 64px; padding: 12px; border: 1.5px solid var(--border); border-radius: var(--r-md); background: transparent; cursor: pointer; color: var(--textPrimary); }
.opt .tx { flex: 1; min-width: 0; display: grid; gap: 2px; }
.opt .tx b { font-size: calc(var(--ts) * 14px); font-weight: 700; color: var(--textPrimary); }
.opt .tx span { font-size: calc(var(--ts) * 12px); color: var(--textSecondary); }
.opt .rd { width: 24px; height: 24px; border-radius: 50%; border: 2px solid var(--textTertiary); display: grid; place-items: center; flex: none; }
.opt .rd svg { width: 16px; height: 16px; color: var(--background); }
.opt.sel { background: var(--cardHigh); border-color: var(--accentText); }
.opt.sel .tx b { font-weight: 800; }
.opt.sel .rd { background: var(--accentText); border-color: var(--accentText); }
.opt.hover { background: color-mix(in srgb, var(--cardHigh) 55%, transparent); }
.opt.pressed { background: color-mix(in srgb, var(--accent) 16%, var(--cardHigh)); }
.opt.focus, .sh-head .x.focus { outline: 2px solid var(--focusRing); outline-offset: 2px; }
.opt:focus-visible, .sh-head .x:focus-visible, .tile:focus-visible, .nav a:focus-visible, .bm-btn:focus-visible { outline: 2px solid var(--focusRing); outline-offset: 2px; }
.sh-head .x.pressed { background: color-mix(in srgb, var(--accent) 16%, transparent); }
.sh-err { display: flex; gap: 8px; margin-top: 12px; color: var(--dangerText); font-size: calc(var(--ts) * 12px); line-height: 1.4; }
.sh-err svg { width: 16px; height: 16px; flex: none; margin-top: 1px; }
/* preview thumbnails: fixed per mode, they do NOT follow the app theme */
.pv { position: relative; width: 56px; height: 40px; border-radius: var(--r-xs); border: 1px solid var(--borderStrong); overflow: hidden; flex: none; display: block; }
.pv .h { position: absolute; inset: 0; background: var(--surface); }
.pv .h.r { clip-path: polygon(100% 0, 100% 100%, 0 100%); }
.pv .h:not(.f):not(.r) { clip-path: polygon(0 0, 100% 0, 0 100%); }
.pv .mb { position: absolute; left: 6px; top: 8px; width: 30px; height: 8px; border-radius: 3px; background: var(--cardHigh); border: 1px solid var(--border); }
.pv .mb.s { top: 19px; width: 22px; background: var(--card); }
.pv .md { position: absolute; right: 7px; bottom: 6px; width: 10px; height: 10px; border-radius: 50%; background: var(--brand); }
.tile.appearance .st { color: var(--textTertiary); }
.filmstrip { display: flex; gap: 10px; overflow-x: auto; padding-bottom: 6px; }
.filmstrip .cell { text-align: center; flex: none; width: 150px; }
.filmstrip .z { width: 390px; zoom: .38; margin: 0 auto; }
.filmstrip figcaption { font-size: 11px; color: #4A4466; }
.wideframe { position: relative; width: min(1024px, 100%); height: 640px; overflow: hidden; border-radius: 12px; border: 1px solid #9C93B8; background: var(--background); color: var(--textPrimary); display: flex; justify-content: center; font-size: 14px; }
.wideframe .wcol { width: 560px; max-width: 100%; height: 100%; background: var(--surface); border-left: 1px solid var(--border); border-right: 1px solid var(--border); }
.wideframe .fcol { height: 100%; display: flex; flex-direction: column; }
.wideframe .sheet { z-index: 3; }
.demo-wrap { display: grid; grid-template-columns: repeat(auto-fit, minmax(390px, 1fr)); gap: 24px; justify-items: center; align-items: start; }
.demo-note { font-size: 13px; max-width: 390px; }
@media (max-width: 560px) { .demo-wrap { grid-template-columns: minmax(0, 1fr); } }
.demo-wrap > * { min-width: 0; width: 100%; max-width: 390px; }
.redline td:first-child { white-space: nowrap; }
`;
  const demo = `<div class="frame h-fixed anim" id="demo" data-theme="dark" data-mode="system">
  ${profileBody({ selected: 'system' })}
  <div id="demo-scrim" class="scrim" hidden></div><div id="demo-sheet" hidden>${sheet('system')}</div>
</div>`;

  const script = `
(function () {
  var ROLES = ${JSON.stringify(Object.fromEntries(['dark', 'light'].map((t) => [t, Object.fromEntries(Object.entries(T[t]).map(([k, v]) => [k, [v.r, v.g, v.b, v.a]]))])))};
  function css(c) { return 'rgba(' + Math.round(c[0]) + ',' + Math.round(c[1]) + ',' + Math.round(c[2]) + ',' + Math.max(0, Math.min(1, c[3])).toFixed(3) + ')'; }
  function lerp(a, b, t) { return a.map(function (v, i) { return v + (b[i] - v) * t; }); }
  function ease(t) { return t * t * (3 - 2 * t); } // close to Curves.easeInOut
  // filmstrip: dark -> light, Flutter Color.lerp per channel (alpha included)
  var cells = document.querySelectorAll('[data-film]');
  cells.forEach(function (el) {
    var t = ease(parseFloat(el.getAttribute('data-film')));
    Object.keys(ROLES.dark).forEach(function (k) { el.style.setProperty('--' + k, css(lerp(ROLES.dark[k], ROLES.light[k], t))); });
  });
  // interactive demo
  var demo = document.getElementById('demo'); if (!demo) return;
  var sheetEl = document.getElementById('demo-sheet'), scrim = document.getElementById('demo-scrim');
  var mq = window.matchMedia('(prefers-color-scheme: dark)');
  var VAL = { system: 'System default', light: 'Light', dark: 'Dark' };
  function apply(mode) {
    demo.setAttribute('data-mode', mode);
    demo.setAttribute('data-theme', mode === 'system' ? (mq.matches ? 'dark' : 'light') : mode);
    demo.querySelector('[data-value]').textContent = VAL[mode];
    demo.querySelector('[data-open]').setAttribute('aria-label', 'Appearance, ' + VAL[mode]);
    sheetEl.querySelectorAll('.opt').forEach(function (o) {
      var on = o.getAttribute('data-id') === mode;
      o.classList.toggle('sel', on); o.setAttribute('aria-checked', on); o.tabIndex = on ? 0 : -1;
      o.querySelector('.rd').innerHTML = on ? '${ic('check').replace(/'/g, "\\'")}' : '';
    });
  }
  mq.addEventListener && mq.addEventListener('change', function () { apply(demo.getAttribute('data-mode')); });
  function open() { scrim.hidden = false; sheetEl.hidden = false; var s = sheetEl.querySelector('.opt.sel'); s && s.focus(); }
  function close() { scrim.hidden = true; sheetEl.hidden = true; demo.querySelector('[data-open]').focus(); }
  demo.querySelector('[data-open]').addEventListener('click', open);
  scrim.addEventListener('click', close);
  sheetEl.querySelector('.x').addEventListener('click', close);
  sheetEl.addEventListener('click', function (e) { var o = e.target.closest('.opt'); if (o) apply(o.getAttribute('data-id')); });
  sheetEl.addEventListener('keydown', function (e) {
    var opts = Array.prototype.slice.call(sheetEl.querySelectorAll('.opt')); var i = opts.indexOf(document.activeElement);
    if (e.key === 'Escape') close();
    else if (i >= 0 && (e.key === 'ArrowDown' || e.key === 'ArrowRight')) { e.preventDefault(); opts[(i + 1) % 3].focus(); apply(opts[(i + 1) % 3].getAttribute('data-id')); }
    else if (i >= 0 && (e.key === 'ArrowUp' || e.key === 'ArrowLeft')) { e.preventDefault(); opts[(i + 2) % 3].focus(); apply(opts[(i + 2) % 3].getAttribute('data-id')); }
    else if (i >= 0 && (e.key === ' ' || e.key === 'Enter')) { e.preventDefault(); apply(opts[i].getAttribute('data-id')); }
  });
  apply('system');
})();`;

  const body = `
<div class="doc">
  <nav class="top"><a href="index.html">Index</a> <a href="ux-theme-1-tokens.html">UX-THEME-1 Tokens</a> <a href="notes.md">notes.md</a></nav>
  <h1>UX-THEME-2: Theme toggle <span class="badge">v1 - In review</span></h1>
  <p class="lead">An <b>Appearance</b> row in Profile &gt; Preferences opens a bottom sheet with three radio options: System default (default), Light, Dark. Selecting applies instantly (animated) and persists (<code>shared_preferences</code>, key <code>spenticals.themeMode</code>, as decided by the CTO). No icon button is added to any app bar. Every frame below is shown in dark and light; all colours are the UX-THEME-1 roles.</p>

  <h2>1. Entry point: Profile &gt; Preferences &gt; Appearance</h2>
  <p>New fourth row after Language, same <code>BmSettingsTile</code> (32 px icon tile, title 13/700, subtitle 11, chevron; min height 56). Icon: <code>brightness_6</code> (half-filled sun) on the lavender tint. Subtitle shows the current choice: "System default", "Light" or "Dark". Nothing else on the page changes.</p>
  <div class="pair">
    <div>${profileFrame('dark', 'system')}<p class="cap">Dark, "System default" selected</p></div>
    <div>${profileFrame('light', 'light')}<p class="cap">Light, "Light" selected (subtitle follows the choice)</p></div>
  </div>

  <h2>2. Bottom sheet: the three selected states</h2>
  <p>Rows are 64 px tall (48 dp minimum), full-row tap target. A row has a preview thumbnail, a two-line label, and a radio. Selection is shown three ways, never colour alone: filled radio with a check mark, a 1.5 px border in <code>accentText</code> on a <code>cardHigh</code> row, and a heavier title. The sheet restyles live while it is open. Scrim = <code>scrim</code> role.</p>
  <p><b>v1.1 notes (CTO round 1):</b> after every change Flutter must announce "Light theme applied" / "Dark theme applied" / "System default theme applied" with <code>SemanticsService.announce</code> (polite / <code>Assertiveness.polite</code>). Selecting a radio with the arrow keys changes the mode immediately (standard radio behaviour), so the app-wide lerp restarts on every key press; the preview thumbnails are static (drawn with fixed <code>BmColors.dark/light</code>) and never animate, so nothing stutters. The save-failure alert must have <code>liveRegion</code> semantics. Dark a11y v1.1 values (border 38 %, tertiary 58 %) apply to the sheet automatically through the roles; the sheet already passes with them.</p>
  <div class="pair">
    ${['system', 'light', 'dark'].map((s) => `<div>${stage('dark', s)}<p class="cap">Dark theme, ${VALUE[s]} selected</p></div><div>${stage('light', s)}<p class="cap">Light theme, ${VALUE[s]} selected</p></div>`).join('')}
  </div>

  <h2>3. States</h2>
  <h3>Settings row (Appearance)</h3>
  <div class="pair"><div>${stateStrip('dark')}<p class="cap">Dark: default, hover, pressed, focus. No disabled state exists for this row.</p></div><div>${stateStrip('light')}<p class="cap">Light: same four states</p></div></div>
  <h3>Radio rows and close button</h3>
  <div class="pair"><div>${optionStates('dark')}<p class="cap">Dark</p></div><div>${optionStates('light')}<p class="cap">Light</p></div></div>
  <h3>Error: preference could not be saved</h3>
  <p>The theme still applies for the current session; an inline <code>role=alert</code> message in the sheet explains the limitation (dangerText 4.5:1+, with an error icon so colour is not the only cue). Choosing an option again retries the save and clears the message. Reading the stored value at startup never shows UI: failure silently falls back to System default.</p>
  <div class="pair"><div>${stage('dark', 'dark', { error: true })}<p class="cap">Dark</p></div><div>${stage('light', 'light', { error: true })}<p class="cap">Light</p></div></div>

  <h2>4. While the theme animates</h2>
  <p>Change = <code>MaterialApp</code> theme animation, <b>250 ms, easeInOut</b>, every role lerped per channel (<code>BmColors.lerp</code>, alpha included) so cards, text, nav and the open sheet cross-fade together; no layout shift, nothing re-mounts, the radio check flips in the same frame. With "reduce motion" (<code>MediaQuery.disableAnimations</code>) the duration is 0. Frames below are computed from the real role values (Dark to Light, eased time):</p>
  <div class="filmstrip">
    ${[0, 0.25, 0.5, 0.75, 1].map((t) => `<figure class="cell" style="margin:0"><div class="z"><div class="frame h-fixed" data-theme="dark" data-film="${t}" style="height:560px">${profileBody({ selected: t > 0.5 ? 'light' : 'dark' })}</div></div><figcaption>${Math.round(t * 250)} ms</figcaption></figure>`).join('')}
  </div>
  <p class="cap" style="max-width:none">Mid-transition frames are intermediate colours by construction; text on them is momentary and exempt from contrast checks.</p>

  <h2>5. Wide screens (1024 px)</h2>
  <p>The sheet does not stretch: <code>constraints: BoxConstraints(maxWidth: 480)</code>, centred, bottom-aligned, same top radius. The app column is the max-width container (shown at 560 px; the exact value is fixed with UX-THEME-7) on <code>background</code>.</p>
  <div class="pair one">
    <div>${wideFrame('dark', 'dark')}<p class="cap" style="max-width:none">Dark, 1024 x 640</p></div>
    <div>${wideFrame('light', 'light')}<p class="cap" style="max-width:none">Light, 1024 x 640</p></div>
  </div>

  <h2>6. Large text (text scale 1.3), light</h2>
  <p>Labels wrap, rows grow (no fixed heights; 64 px is a minimum), the sheet scrolls when taller than 92 % of the screen and the close button stays at the top of the sheet. Dark behaves identically.</p>
  <div class="pair"><div>${stage('light', 'system', { ts: 1.3 })}<p class="cap">Light, text scale 1.3, System default selected</p></div><div>${stage('dark', 'dark', { ts: 1.3 })}<p class="cap">Dark, text scale 1.3</p></div></div>

  <h2>7. Try it</h2>
  <div class="demo-wrap"><div>${demo}</div>
  <div class="demo-note"><p>Interactive: tap Appearance, then a row (or use Arrow keys / Space / Enter, Esc closes). "System default" follows your browser's <code>prefers-color-scheme</code> live. Persistence is not part of the mockup.</p></div></div>

  <h2>8. Redlines</h2>
  <div class="scroll"><table class="t redline"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
    <tr><td>Appearance row</td><td><code>BmSettingsTile</code>: icon <code>Icons.brightness_6_rounded</code> 18 in a 32 x 32 tile (<code>AppRadius.xs</code> 8, accent 16 % tint, icon <code>accentText</code>), title "Appearance" 13/700 <code>textPrimary</code>, subtitle 11 <code>textTertiary</code>, chevron <code>textTertiary</code>; padding 12 x 11; min height 56; divider <code>border</code> (last row has none)</td></tr>
    <tr><td>Sheet</td><td><code>showModalBottomSheet</code>, <code>isScrollControlled</code>, bg <code>surfaceHigh</code>, top radius <code>AppRadius.xl</code> 18, 1 px top <code>border</code>, shadow 0 -8 24 <code>shadow</code>, padding 20 / 8 / 20 / 24 + safe area, max width 480, max height 92 %, barrier <code>scrim</code>, drag handle 36 x 4 <code>textTertiary</code> @ 55 %</td></tr>
    <tr><td>Header</td><td>"Appearance" 18/800 <code>textPrimary</code>; close <code>IconButton</code> 48 x 48, icon 24 <code>textSecondary</code>, tooltip "Close"; help text 13 <code>textSecondary</code>, 12 px below the header</td></tr>
    <tr><td>Radio row</td><td>min height 64, padding 12, gap 12, radius <code>AppRadius.md</code> 12, 1.5 px border (<code>border</code>; selected <code>accentText</code>), selected fill <code>cardHigh</code>; title 14/700 (selected 14/800) <code>textPrimary</code>; description 12 <code>textSecondary</code> (NOT tertiary); rows 8 apart</td></tr>
    <tr><td>Radio</td><td>24 circle, 2 px <code>textTertiary</code> ring; selected: fill + ring <code>accentText</code>, 16 px check icon in <code>background</code> role (7:1 on the fill in both themes)</td></tr>
    <tr><td>Preview thumbnail</td><td>56 x 40, radius 8, 1 px <code>borderStrong</code>; drawn with <code>BmColors.dark</code> / <code>BmColors.light</code> directly (fixed, does not follow the app theme): surface fill, two card bars, brand dot. System = diagonal split (dark top-left, light bottom-right). Decorative, excluded from semantics</td></tr>
    <tr><td>Focus</td><td>2 px <code>focusRing</code> outline, 2 px offset (inside the tile for list rows), on every row, the close button and nav items</td></tr>
    <tr><td>Hover / pressed</td><td>row hover: <code>cardHigh</code> @ 55 %; pressed: accent 16 % over <code>cardHigh</code> (ripple); tile hover <code>cardHigh</code></td></tr>
    <tr><td>Error</td><td>12/400 <code>dangerText</code> + 16 px error icon, 12 px below the group, <code>liveRegion</code></td></tr>
  </tbody></table></div>
</div>`;
  return shell({ title: 'Spenticals Theme Toggle', body, extraCss: css, script });
}
module.exports = { build };
