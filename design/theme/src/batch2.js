'use strict';
// Batch 2: UX-THEME-11 Profile, 12 Edit-profile dialog, 5 OTP, 6 Forgot/Reset. Roles only, no new role.
const { shell, ic, nav } = require('./lib');
const A = require('./auth');

const pair = (fn, cap = '') => `<div class="pair">${['dark', 'light'].map((t) => `<div>${fn(t)}<p class="cap">${t === 'dark' ? 'Dark' : 'Light'}${cap ? ', ' + cap : ''}</p></div>`).join('')}</div>`;
const topnav = (cur, links) => `<nav class="top"><a href="index.html">Index</a> <a href="ux-theme-1-tokens.html">UX-THEME-1</a> ${links}</nav>`;

const CSS = A.CSS + `
.sw { position: relative; width: 36px; height: 20px; border-radius: 14px; flex: none; background: var(--success); }
.sw::after { content: ""; position: absolute; top: 3px; right: 3px; width: 14px; height: 14px; border-radius: 50%; background: var(--onBrand); }
.sw.off { background: var(--field); border: 1px solid var(--borderStrong); } .sw.off::after { right: auto; left: 2px; top: 2px; background: var(--textTertiary); }
[data-theme="darkA11y"] .sw::after { background: var(--background); }
.pf-hdr { padding: 16px 20px 24px; background: linear-gradient(135deg, var(--backgroundGradientStart), var(--surface)); text-align: center; }
.pf-stats { display: grid; grid-template-columns: repeat(3, 1fr); background: var(--card); border-bottom: 1px solid var(--border); }
.pf-stats > div { padding: 12px 4px; text-align: center; border-right: 1px solid var(--border); } .pf-stats > div:last-child { border-right: 0; }
.pf-body { padding: 16px; }
.badge48 { width: 56px; height: 56px; border-radius: 16px; display: grid; place-items: center; }
.badge48 svg { width: 28px; height: 28px; }
.badge48.brand { background: color-mix(in srgb, var(--brand) 20%, transparent); border: 1px solid color-mix(in srgb, var(--brand) 35%, transparent); color: var(--accentText); }
.badge48.amber { background: color-mix(in srgb, var(--amber) 18%, transparent); border: 1px solid color-mix(in srgb, var(--amber) 35%, transparent); color: var(--amberText); }
.badge48.success { background: color-mix(in srgb, var(--success) 18%, transparent); border: 1px solid color-mix(in srgb, var(--success) 35%, transparent); color: var(--successText); }
.backbtn { width: 48px; height: 48px; margin-left: -12px; display: grid; place-items: center; color: var(--textPrimary); background: none; border: 0; border-radius: 50%; }
.backbtn svg { width: 24px; height: 24px; }
.note-ok { display: flex; gap: 8px; color: var(--successText); font-size: calc(var(--ts) * 12px); line-height: 1.4; margin-top: 12px; } .note-ok svg { width: 16px; height: 16px; flex: none; margin-top: 1px; }
.resend { display: flex; justify-content: center; margin-top: 4px; }
.resend a, .resend span { display: inline-flex; align-items: center; gap: 6px; min-height: 48px; padding: 0 12px; font-size: calc(var(--ts) * 14px); font-weight: 700; text-decoration: none; }
.resend a { color: var(--accentText); } .resend span { color: var(--textSecondary); font-weight: 500; } .resend svg { width: 16px; height: 16px; } .resend .cd { font-variant-numeric: tabular-nums; font-weight: 700; }
.otp.big { margin: 8px 0 4px; }
.otpmsg { display: flex; gap: 6px; justify-content: center; margin-top: 8px; color: var(--dangerText); font-size: calc(var(--ts) * 12px); } .otpmsg svg { width: 14px; height: 14px; flex: none; margin-top: 1px; }
.dlgstage { position: relative; height: 640px; overflow: hidden; border-radius: 26px; background: var(--surface); color: var(--textPrimary); border: 1px solid #9C93B8; font-size: calc(var(--ts) * 14px); }
.dlgstage .bg { padding: 16px; opacity: 1; }
.dlgstage .scrim { position: absolute; inset: 0; background: var(--scrim); z-index: 2; }
.dlg { position: absolute; z-index: 3; left: 40px; right: 40px; top: 50%; transform: translateY(-50%); background: var(--surfaceHigh); border-radius: var(--r-xl); padding: 24px; box-shadow: 0 12px 32px var(--shadow); max-height: 92%; overflow: auto; }
.dlgstage.w { width: 100%; }
.dlg.wide { left: 50%; right: auto; width: 360px; transform: translate(-50%, -50%); }
.dlg h2 { margin: 0 0 16px; font-size: calc(var(--ts) * 24px); font-weight: 400; color: var(--textPrimary); line-height: 1.2; }
.dlg .ff { display: block; margin-bottom: 10px; }
.dlg .ff .box { display: block; min-height: 56px; padding: 8px 14px; background: var(--field); border: 1px solid var(--borderStrong); border-radius: var(--r-md); }
.dlg .ff .box small { display: block; font-size: calc(var(--ts) * 12px); color: var(--textSecondary); }
.dlg .ff .box span { display: block; color: var(--textPrimary); font-size: calc(var(--ts) * 14px); margin-top: 2px; }
.dlg .ff.focus .box { border-color: var(--brand); border-width: 1.2px; } .dlg .ff.err .box { border-color: var(--danger); }
.dlg .ff .msg { display: flex; gap: 6px; margin: 6px 4px 0; color: var(--dangerText); font-size: calc(var(--ts) * 12px); } .dlg .ff .msg svg { width: 14px; height: 14px; flex: none; margin-top: 1px; }
.dlg .acts { display: flex; justify-content: flex-end; gap: 8px; margin-top: 14px; }
.tb { min-height: 48px; min-width: 64px; padding: 0 14px; border: 0; background: none; border-radius: var(--r-xl); font-size: calc(var(--ts) * 14px); font-weight: 700; color: var(--accentText); display: inline-flex; align-items: center; gap: 8px; cursor: pointer; }
.tb.cancel { color: var(--textSecondary); font-weight: 500; } .tb[disabled] { opacity: .5; cursor: not-allowed; }
.tb.focus { outline: 2px solid var(--focusRing); outline-offset: 2px; }
.tb .spin { width: 16px; height: 16px; border-radius: 50%; border: 2px solid currentColor; border-right-color: transparent; animation: spin .8s linear infinite; }
.snack { position: absolute; z-index: 4; left: 16px; right: 16px; bottom: 16px; padding: 14px 16px; border-radius: var(--r-xs); background: var(--textPrimary); color: var(--background); font-size: calc(var(--ts) * 14px); line-height: 1.4; box-shadow: 0 6px 18px var(--shadow); }
.wideframe.p { position: relative; width: min(1024px, 100%); height: 700px; background: var(--background); display: flex; justify-content: center; overflow: hidden; border-radius: 12px; border: 1px solid #9C93B8; color: var(--textPrimary); }
.wideframe.p .wcol { width: 560px; max-width: 100%; height: 100%; background: var(--surface); border-left: 1px solid var(--border); border-right: 1px solid var(--border); overflow: hidden; position: relative; }
.wideframe.p .scrim { position: absolute; inset: 0; background: var(--scrim); z-index: 2; }
`;

// ---------- UX-THEME-11 Profile ----------
const tile = (i, c, t, s, extra = '') => `<button class="tile"><span class="ic ${c}">${ic(i)}</span><span class="tx"><span class="tt" style="display:block">${t}</span>${s ? `<span class="st" style="display:block">${s}</span>` : ''}</span>${extra || `<span class="chev">${ic('chev')}</span>`}</button>`;
function profile(theme, { verified = true, ts = 1, mode = 'System default', bio = true, signedOut = false, bare = false, h = 0 } = {}) {
  if (signedOut) {
    return `<div class="frame anim" data-theme="${theme}" style="--ts:${ts};min-height:420px;display:grid;place-items:center;padding:24px"><div style="width:100%"><p class="body" style="text-align:center;margin:0 0 16px">You are signed out.</p><button class="bm-btn primary">Log In</button></div></div>`;
  }
  return `<div class="${bare ? 'pbare' : 'frame'} anim" ${bare ? '' : `data-theme="${theme}"`} style="--ts:${ts};${h ? `height:${h}px;overflow:hidden;position:relative;` : ''}display:flex;flex-direction:column;background:var(--surface)">
  <div class="pf-hdr">
    <div style="display:flex;justify-content:flex-end"><button class="bm-btn secondary inline" style="padding:8px 14px">Edit ${ic('edit')}</button></div>
    <div class="ring big" style="margin:8px auto 0"><span>PS</span></div>
    <div style="font-size:calc(var(--ts)*20px);font-weight:800;margin-top:12px;color:var(--textPrimary)">Priya Sharma</div>
    <div class="caption" style="margin-top:4px">priya.sharma@example.com &nbsp;|&nbsp; +91 98765 43210</div>
    <div style="display:flex;gap:8px;justify-content:center;margin-top:12px;flex-wrap:wrap"><span class="pill accent">${ic('premium')}Free</span>${verified ? `<span class="pill success">${ic('check')}Verified</span>` : `<span class="pill amber">${ic('info')}Unverified</span>`}</div>
  </div>
  <div class="pf-stats"><div><div style="font-size:calc(var(--ts)*18px);font-weight:900">3</div><div class="caption">Plans</div></div><div><div style="font-size:calc(var(--ts)*18px);font-weight:900">2</div><div class="caption">Groups</div></div><div><div style="font-size:calc(var(--ts)*18px);font-weight:900">128</div><div class="caption">Transactions</div></div></div>
  <div class="pf-body" style="flex:1">
    <div class="sec-label">Preferences</div>
    <div class="bm-card flush">${tile('rupee', 'accent', 'Currency', 'INR')}${tile('bell', 'success', 'Notifications', 'Email, SMS, WhatsApp, Push')}${tile('globe', 'amber', 'Language', 'en-IN')}${tile('appearance', 'accent', 'Appearance', mode)}${tile('sync', 'success', 'Sync status', 'All changes synced')}</div>
    <div class="sec-label" style="margin-top:18px">Security</div>
    <div class="bm-card flush">${tile('lock', 'danger', 'Change Password', '')}${tile('verified', 'success', 'Biometric Login', 'Fingerprint / Face ID', '<span class="sw" role="switch" aria-checked="true" aria-label="Biometric Login"></span>')}</div>
    <div style="margin-top:18px"><button class="bm-btn danger">Sign Out ${ic('logout')}</button></div>
  </div>
  ${nav(3)}</div>`;
}
function buildProfile() {
  const wide = (t) => `<div class="wideframe p anim" data-theme="${t}"><div class="wcol">${profile(t, { bare: true, h: 700 })}</div></div>`;
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-2-toggle.html">UX-THEME-2</a> <a href="ux-theme-12-edit-profile.html">UX-THEME-12</a> <a href="notes-ux-theme-11.md">notes</a>')}
  <h1>UX-THEME-11: Profile <span class="badge">v1 - In review</span></h1>
  <p class="lead">Gradient header (avatar ring, name, contact, pills), stats strip, Preferences (Currency, Notifications, Language, <b>Appearance</b> from UX-THEME-2), Security (Change Password, Biometric switch), Sign Out, bottom nav (Profile active). Roles only. Dark frames show today's dark values.</p>
  <h2>1. Default (verified)</h2>${pair((t) => profile(t), '390 px')}
  <h2>2. Unverified, and signed out</h2><p>Unverified swaps the green pill for the amber pill with an info icon (text differs too). The signed-out state keeps today's behaviour: a single Log In button.</p>
  ${pair((t) => profile(t, { verified: false, mode: 'Dark' }), 'unverified, Appearance = Dark')}${pair((t) => profile(t, { signedOut: true }), 'signed out')}
  <h2>3. Large text (1.3)</h2>${pair((t) => profile(t, { ts: 1.3 }), 'text scale 1.3')}
  <h2>4. Wide (1024)</h2><p>The 560 px column on <code>background</code>; header, nav inside the column.</p>
  <div class="pair one"><div>${wide('dark')}<p class="cap" style="max-width:none">Dark 1024</p></div><div>${wide('light')}<p class="cap" style="max-width:none">Light 1024</p></div></div>
  <h2>5. Redlines and roles</h2><div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Header</td><td>gradient <code>backgroundGradientStart</code> to <code>surface</code>; Edit = secondary <code>BmButton</code> (border <code>borderStrong</code>, label <code>textSecondary</code>), 48 high; avatar ring 72 px (3 px gradient <code>brand</code> to <code>amber</code>, inner <code>surface</code>, initials 22/900); name 20/800 <code>textPrimary</code>; contact 12 <code>textTertiary</code></td></tr>
  <tr><td>Pills</td><td>Free = accent pill (dark v1.1: white label, lavender icon); Verified = success pill; Unverified = amber pill</td></tr>
  <tr><td>Stats strip</td><td><code>card</code> fill, <code>border</code> bottom and dividers; value 18/900 <code>textPrimary</code>, label 12 <code>textTertiary</code></td></tr>
  <tr><td>Settings tiles</td><td><code>BmSettingsTile</code> inside <code>BmCard</code> (flush): icon tile 32, tints from <code>accent</code>/<code>success</code>/<code>amber</code>/<code>danger</code>; icon colour: <code>accentText</code>, <code>success</code>, <code>amber</code>, <code>dangerText</code> (graphic roles; light derived); title 13/700, subtitle 11 <code>textTertiary</code>, min height 56; section labels 11/800 uppercase <code>textTertiary</code></td></tr>
  <tr><td>Switch (Biometric)</td><td>36 x 20: on = <code>success</code> track + <code>onBrand</code> thumb; off = <code>field</code> track + 1 px <code>borderStrong</code> + <code>textTertiary</code> thumb (shape differs, not colour alone); the whole 56 px tile is the tap target; semantics switch, "Biometric Login, on"</td></tr>
  <tr><td>Sign Out</td><td>danger <code>BmButton</code>: <code>danger</code> 12 % fill, 25 % border, label + icon <code>dangerText</code> (6.2:1 light / 8.5:1 dark)</td></tr>
  <tr><td>Nav</td><td>as UX-THEME-1 (Profile active)</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals Profile', body, extraCss: CSS });
}

// ---------- UX-THEME-12 Edit-profile dialog ----------
const ff = (label, val, st = '', msg = '') => `<label class="ff ${st}"><span class="box"><small>${label}</small><span>${val}</span></span>${msg ? `<span class="msg" role="alert">${ic('error')}<span>${msg}</span></span>` : ''}</label>`;
function dialog(theme, { state = 'default', ts = 1, wide = false } = {}) {
  const saving = state === 'saving';
  const fields = state === 'error'
    ? ff('Full name', 'Priya Sharma') + ff('Phone', '98765 43', 'err focus', 'Enter a valid phone number, for example +919876543210.') + ff('Currency', 'INR') + ff('Locale', 'en-IN')
    : ff('Full name', 'Priya Sharma', state === 'default' ? 'focus' : '') + ff('Phone', '+91 98765 43210') + ff('Currency', 'INR') + ff('Locale', 'en-IN');
  const bgp = `<div class="bg"><div class="caption">Profile page behind the scrim</div><div class="bm-card" style="margin-top:12px"><div class="t-sec">Priya Sharma</div><div class="caption">priya.sharma@example.com</div></div><div class="bm-card" style="margin-top:12px"><div class="t-sec">Preferences</div></div></div>`;
  return `<div class="dlgstage anim ${wide ? 'w' : ''}" data-theme="${theme}" style="--ts:${ts}">${bgp}<div class="scrim"></div>
  <div class="dlg ${wide ? 'wide' : ''}" role="dialog" aria-modal="true" aria-label="Edit profile"><h2>Edit profile</h2>${fields}
    <div class="acts"><button class="tb cancel" ${saving ? 'disabled' : ''}>Cancel</button><button class="tb ${state === 'focus' ? 'focus' : ''}" ${saving ? 'disabled aria-busy="true"' : ''}>${saving ? '<span class="spin"></span>Saving...' : 'Save'}</button></div></div>
  ${state === 'failed' ? '<div class="snack" role="status">Couldn\'t update your profile. Check your connection and try again.</div>' : ''}</div>`;
}
function buildDialog() {
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-11-profile.html">UX-THEME-11</a> <a href="notes-ux-theme-12.md">notes</a>')}
  <h1>UX-THEME-12: Edit-profile dialog <span class="badge">v1 - In review</span></h1>
  <p class="lead"><code>AlertDialog</code> opened from Profile > Edit. Four fields (Full name, Phone, Currency, Locale), Cancel and Save. Light is the counterpart: dialog surface <code>surfaceHigh</code> (white), scrim <code>scrim</code>. Layout, copy and sizes follow the current dialog (Material default 40 / 24 inset); the dialog radius is set to <code>AppRadius.xl</code> 18 in both themes (Material default 28 today; same change for dark, shape only).</p>
  <h2>1. Default (first field focused)</h2>${pair((t) => dialog(t), '390 px')}
  <h2>2. Validation error, and saving</h2><p>Error: <code>danger</code> border + <code>dangerText</code> message with icon below the field, <code>role=alert</code>; Save stays enabled so it can be retried. Saving: both buttons disabled, Save shows a spinner and "Saving...", dialog cannot be dismissed (barrier and Back ignored) until the request ends.</p>
  ${pair((t) => dialog(t, { state: 'error' }), 'invalid phone')}${pair((t) => dialog(t, { state: 'saving' }), 'saving')}
  <h2>3. Save failed (snackbar)</h2><p>Existing behaviour: the dialog closes after the attempt and a SnackBar shows <code>apiErrorMessage</code>. Snackbar = inverse: <code>textPrimary</code> fill with <code>background</code> text (19.4:1 / 17.3:1).</p>${pair((t) => dialog(t, { state: 'failed' }), 'snackbar copy')}
  <h2>4. Keyboard focus, text scale 1.3, wide</h2>${pair((t) => dialog(t, { state: 'focus' }), 'focus on Save')}${pair((t) => dialog(t, { ts: 1.3 }), 'text scale 1.3 (dialog scrolls inside 92 % of the height)')}
  <div class="pair one">${['dark', 'light'].map((t) => `<div>${dialog(t, { wide: true })}<p class="cap" style="max-width:none">${t} 1024: dialog 360 px, centred</p></div>`).join('')}</div>
  <h2>5. Redlines and roles</h2><div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Dialog</td><td><code>surfaceHigh</code>, radius 18, padding 24, shadow 0 12 32 <code>shadow</code>, inset 40 x 24 (max width 400 on wide), barrier <code>scrim</code>; title "Edit profile" 24 regular <code>textPrimary</code>, 16 below</td></tr>
  <tr><td>Field</td><td>floating-label <code>TextField</code> from <code>InputDecorationTheme</code>: fill <code>field</code>, 1 px <code>borderStrong</code>, radius 12, min height 56; label 12 <code>textSecondary</code>, value 14 <code>textPrimary</code>; focus <code>brand</code> 1.2 px (dark v1.1 <code>focusRing</code> 2 px); error <code>danger</code> + 12 <code>dangerText</code> message; fields 10 apart</td></tr>
  <tr><td>Actions</td><td>Cancel <code>textSecondary</code> 14/500, Save <code>accentText</code> 14/700 (dark lavender 6.0:1, light 7.9:1); both 48 high, min width 64, 8 apart, right-aligned; focus <code>focusRing</code> 2 px</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals Edit Profile Dialog', body, extraCss: CSS });
}

// ---------- shared OTP / reset widgets ----------
const cdBtn = (text, aria) => `<button class="bm-btn locked" aria-disabled="true" aria-label="${aria}">${ic('timer')}<span>${text}</span></button>`;
const banner429 = (title, body) => `<div class="banner lock" role="alert">${ic('timer')}<span style="flex:1"><b>${title}</b><br>${body}</span></div>`;
const resendCounting = `<div class="resend"><span aria-label="Resend code in 30 seconds">${ic('timer')}Resend code in <span class="cd">0:30</span></span></div>`;
const resendReady = `<div class="resend"><a href="#">Did not receive it? Resend</a></div>`;
const resend429 = `<div class="resend"><span aria-label="Resend unavailable. Try again in 12 minutes">${ic('timer')}Try again in <span class="cd">11:48</span></span></div>`;
const boxes = (vals, cls = '') => `<div class="otp big">${vals.map((v, i) => `<b class="${v === '_' ? (i === vals.findIndex((x) => x === '_') && cls !== 'err' ? 'active' : '') : cls === 'err' ? 'err' : 'filled'}">${v === '_' ? '&nbsp;' : v}</b>`).join('')}</div>`;

function otpScreen(theme, o = {}) {
  const { stage = 'request', ts = 1 } = o;
  const head = `<button class="backbtn" aria-label="Back">${ic('back')}</button>${A.logo}<div style="margin-top:24px" class="badge48 brand">${ic('verified')}</div><h1 class="t-page" style="margin:16px 0 0">Verify your login</h1><p class="caption" style="margin:4px 0 20px">Enter your registered email or phone and request a one-time code.</p>`;
  const email = A.field({ label: 'Email or phone', ph: '', value: 'priya.sharma@example.com', icon: 'mail', state: stage === 'loadingSend' ? 'disabled' : '' });
  let inner = '';
  if (stage === 'request') inner = A.field({ label: 'Email or phone', ph: 'you@example.com', icon: 'mail', state: 'focused' }) + `<div style="margin-top:14px"><button class="bm-btn primary">Send OTP ${ic('sms')}</button></div>`;
  if (stage === 'loadingSend') inner = email + `<div style="margin-top:14px"><button class="bm-btn busy loading" aria-busy="true">Sending...</button></div>`;
  if (stage === 'sent' || stage === 'ready' || stage === 'error' || stage === 'verifying' || stage === 'expired') {
    const vals = stage === 'sent' ? ['4', '8', '1', '_', '_', '_'] : ['4', '8', '1', '0', '2', '7'];
    const msg = stage === 'error' ? `<div class="otpmsg" role="alert">${ic('error')}<span>That code is incorrect. 2 attempts left.</span></div>` : stage === 'expired' ? `<div class="otpmsg" role="alert">${ic('error')}<span>This code has expired. Request a new one.</span></div>` : '';
    const verify = stage === 'verifying' ? `<button class="bm-btn busy loading" aria-busy="true">Verifying...</button>` : stage === 'sent' ? `<button class="bm-btn primary disabled" aria-disabled="true">Verify OTP</button>` : `<button class="bm-btn primary">Verify OTP</button>`;
    inner = email + `<div class="label" style="margin:16px 0 4px;text-align:center">Enter the 6-digit code</div>${boxes(vals, stage === 'error' || stage === 'expired' ? 'err' : '')}${msg}
      <div class="note-ok">${ic('check')}<span>If the account exists, a code was sent. Enter it above.</span></div><p class="caption" style="margin:6px 0 16px">OTP expires in 5 minutes</p>${verify}
      ${stage === 'ready' || stage === 'error' || stage === 'expired' ? resendReady : resendCounting}`;
  }
  if (stage === 'throttled') inner = email + `<div style="margin-top:16px">${banner429('Too many OTP requests.', 'Try again in 12 minutes.')}</div><div style="margin-top:14px">${cdBtn('Try again in <span class="cd">11:48</span>', 'Send OTP. Try again in 11 minutes')}</div>${resend429}`;
  return `<div class="frame anim authf" data-theme="${theme}" style="--ts:${ts}"><div class="auth">${head}${inner}<div style="text-align:center;margin-top:8px"><a class="lnk big" href="#">Back to login</a></div></div></div>`;
}
function buildOtp() {
  const S = (st, cap) => pair((t) => otpScreen(t, { stage: st }), cap);
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-4-auth.html">UX-THEME-4</a> <a href="notes-ux-theme-5.md">notes</a>')}
  <h1>UX-THEME-5: OTP page <span class="badge">v1 - In review</span></h1>
  <p class="lead">Two phases on one page: request a code (identifier + Send OTP), then enter the 6-digit code (<code>BmOtpBoxes</code>) with Verify and a Resend control. The countdown button and the 429 banner are the <b>same components as the login lockout in UX-THEME-4</b> (<code>warningContainer</code> banner, <code>field</code>/<code>borderStrong</code>/<code>textSecondary</code> disabled countdown with timer icon). Roles only. Dark frames show today's values.</p>
  <h2>1. Request</h2>${S('request', 'request code, focused field')}${S('loadingSend', 'sending')}
  <h2>2. Code entry: resend countdown (30 s)</h2><p>After sending, the Resend control is a disabled line "Resend code in 0:30" (timer icon, <code>textSecondary</code>, tabular digits). Semantics: label "Resend code in 30 seconds", updated every 10 s (not every second); when it reaches 0 the control becomes the enabled link "Did not receive it? Resend" (<code>accentText</code>, 48 high) and "You can resend the code now" is announced (polite).</p>
  ${S('sent', 'code partly entered; Verify disabled until 6 digits; active box has the amber border')}${S('ready', 'countdown finished: Resend enabled, code complete')}
  <h2>3. Errors</h2><p>Wrong code: all six boxes get the <code>danger</code> border and a <code>dangerText</code> message with icon ("That code is incorrect. 2 attempts left."), <code>role=alert</code>; boxes keep their digits so the user can edit one. Expired code: same pattern, copy "This code has expired. Request a new one."</p>
  ${S('error', 'wrong code')}${S('expired', 'expired')}${S('verifying', 'verifying')}
  <h2>4. Too many requests (HTTP 429)</h2><p>Banner "Too many OTP requests. Try again in 12 minutes." from the server message; Send/Resend show the disabled countdown "Try again in 11:48" (<code>Retry-After</code>, mm:ss); the email stays filled; never treated as offline. Re-enable is announced "You can request a new code now" (polite).</p>${S('throttled', '429')}
  <h2>5. Large text 1.3</h2>${pair((t) => otpScreen(t, { stage: 'error', ts: 1.3 }), 'text scale 1.3, error state')}
  <h2>6. Redlines and roles</h2><div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Icon badge</td><td>56 x 56, radius 16, <code>brand</code> 20 % fill + 35 % border, icon 28 <code>accentText</code> (5.2:1+ on the tint, both themes)</td></tr>
  <tr><td>OTP boxes</td><td>42 x 48, gap 8, radius 10, 20/800 <code>textPrimary</code>; empty: <code>field</code> + <code>borderStrong</code>; filled: <code>brand</code> 20 % + <code>brand</code> border; active (next box): amber border (derived in light) + brand tint; error: <code>danger</code> border. State is also carried by the digit / cursor and the message below, not colour alone. Dark v1.1: empty border white 38 %</td></tr>
  <tr><td>Countdown / 429</td><td>exactly the UX-THEME-4 components: banner <code>warningContainer</code> + 1 px <code>amberText</code> + timer icon; button <code>field</code> fill + <code>borderStrong</code> + <code>textSecondary</code>; resend link <code>accentText</code>; all text pairs in tokens.md</td></tr>
  <tr><td>Messages</td><td>success note 12 <code>successText</code> + check icon; expiry caption 12 <code>textTertiary</code>; errors 12 <code>dangerText</code> + icon</td></tr>
  <tr><td>Targets</td><td>Resend 48 high, Back to login 48, buttons 48</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals OTP', body, extraCss: CSS });
}

// ---------- UX-THEME-6 Forgot / Reset ----------
const steps = (cur) => { const L = ['Identify', 'Token', 'New password']; return `<div class="steps">${L.map((_, i) => `<div class="c ${i <= cur ? 'on' : ''}">${i + 1}</div>${i < 2 ? `<div class="l ${i < cur ? 'on' : ''}"></div>` : ''}`).join('')}</div><div style="display:flex;justify-content:space-between;margin:8px 0 20px;font-size:calc(var(--ts)*10px);font-weight:600">${L.map((l, i) => `<span style="color:var(--${i === cur ? 'accentText' : 'textTertiary'})">${l}</span>`).join('')}</div>`; };
function forgot(theme, { stage = 0, ts = 1, err = '', throttled = false } = {}) {
  if (stage === 3) {
    return `<div class="frame anim authf" data-theme="${theme}" style="--ts:${ts}"><div class="auth"><button class="backbtn" aria-label="Back">${ic('back')}</button>
    <div class="badge48 success" style="margin-top:8px">${ic('check')}</div><h1 class="t-page" style="margin:16px 0 0">Password updated</h1><p class="caption" style="margin:4px 0 20px">Your password was changed. You can now log in with the new password. You've been signed out on your other devices.</p>
    <div class="note-ok" role="status" style="margin:0 0 20px">${ic('check')}<span>Password reset successfully.</span></div><button class="bm-btn primary">Back to Login</button></div></div>`;
  }
  const idf = A.field({ label: 'Email or phone', ph: '', value: 'priya.sharma@example.com', icon: 'mail', state: stage > 0 ? 'disabled' : '' });
  const tok = A.field({ label: 'Reset token', ph: 'Enter the reset code you received', icon: 'key', state: stage === 1 ? 'focused' : err ? 'error' : '', value: stage === 2 ? '482910' : '', msg: err });
  const pw = A.field({ label: 'New password', ph: '••••••••', value: 'Str0ng#Pass1', password: true, icon: 'lock', trailing: A.eye(), state: 'focused' });
  let b = '';
  b += stage === 0 ? idf + `<div style="margin-top:14px">${throttled ? A.lockBanner(15).replace('Too many failed login attempts.', 'Too many reset requests.') : ''}</div><div style="margin-top:6px">${throttled ? cdBtn('Try again in <span class="cd">14:32</span>', 'Send Reset Token. Try again in 14 minutes') : '<button class="bm-btn primary">Send Reset Token</button>'}</div>` : '';
  if (stage >= 1) b += idf + `<div class="note-ok">${ic('check')}<span>If the account exists, a reset code was sent. Enter it below.</span></div><div style="height:14px"></div>${tok}`;
  if (stage === 2) b += `<div style="height:14px"></div>${pw}${A.strength('strong')}`;
  if (stage >= 1) b += `<div style="margin-top:20px">${err ? `<div style="margin-bottom:16px">${A.errBanner(err)}</div>` : ''}<button class="bm-btn primary ${stage === 1 ? 'disabled' : ''}" ${stage === 1 ? 'aria-disabled="true"' : ''}>${stage === 1 ? 'Continue' : 'Reset Password'}</button></div>`;
  return `<div class="frame anim authf" data-theme="${theme}" style="--ts:${ts}"><div class="auth"><button class="backbtn" aria-label="Back">${ic('back')}</button>
    <div class="badge48 amber" style="margin-top:8px">${ic('lockopen')}</div><h1 class="t-page" style="margin:16px 0 0">Forgot password?</h1><p class="caption" style="margin:4px 0 20px">Request a reset token, then set a new password for your account.</p>
    ${steps(Math.min(stage, 2))}${b}<div style="text-align:center;margin-top:8px"><button class="bm-btn ghost">Back to Login</button></div></div></div>`;
}
function buildForgot() {
  const F = (o, cap) => pair((t) => forgot(t, o), cap);
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-4-auth.html">UX-THEME-4</a> <a href="ux-theme-5-otp.html">UX-THEME-5</a> <a href="notes-ux-theme-6.md">notes</a>')}
  <h1>UX-THEME-6: Forgot + Reset password <span class="badge">v1 - In review</span></h1>
  <p class="lead">One page, three progressive steps (<code>BmStepIndicator</code>: Identify, Token, New password) and a success state. The 429 banner and countdown are the UX-THEME-4/5 components. Amber icon badge matches the current page. Roles only. Dark frames show today's values.</p>
  <h2>1. Step 1: identify</h2>${F({ stage: 0 }, 'step 1')}${F({ stage: 0, throttled: true }, 'step 1, HTTP 429 (Retry-After)')}
  <h2>2. Step 2: token sent</h2>${F({ stage: 1 }, 'step 2, token field focused, Continue disabled until a code is typed')}
  <h2>3. Step 3: new password</h2>${F({ stage: 2 }, 'step 3, strength "Strong"')}${F({ stage: 2, err: 'Reset token is invalid or has expired.' }, 'invalid / expired token: field error + banner')}
  <h2>4. Success</h2><p>New state (the current page only navigates back): a <code>success</code> badge with a check, title "Password updated", a <code>successText</code> note with check (<code>role=status</code>), single primary "Back to Login". The page is a dead end on purpose: no back to the form.</p>${F({ stage: 3 }, 'success')}
  <h2>5. Large text 1.3</h2>${pair((t) => forgot(t, { stage: 2, ts: 1.3, err: 'Reset token is invalid or has expired.' }), 'text scale 1.3')}
  <h2>6. Redlines and roles</h2><div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Back</td><td>48 x 48 icon button, icon 24 <code>textPrimary</code>, semantics "Back"</td></tr>
  <tr><td>Badge</td><td>56 x 56, radius 16: amber (<code>amber</code> 18 % fill, 35 % border, icon <code>amberText</code> 5.3:1+) for forgot; <code>success</code> variant for success (icon <code>successText</code>)</td></tr>
  <tr><td>Step indicator</td><td><code>BmStepIndicator</code>: circles 26; done/current <code>brand</code> + <code>onBrand</code> number; upcoming <code>field</code> + <code>textTertiary</code>; connector 2 px <code>brand</code> / <code>field</code>; current label <code>accentText</code> 10/600, others <code>textTertiary</code>; the number and the label also mark the step</td></tr>
  <tr><td>Fields / strength / banners</td><td>as UX-THEME-4 (identifier disabled once the token is sent)</td></tr>
  <tr><td>Success note</td><td>12 <code>successText</code> + check; "Password updated" 22/800</td></tr>
  <tr><td>Copy</td><td>"Forgot password?", "Request a reset token, then set a new password for your account.", "Send Reset Token", "If the account exists, a reset code was sent. Enter it below.", "Reset Password", "Back to Login", "Reset token is invalid or has expired.", "Too many reset requests. Try again in N minutes."</td></tr></tbody></table></div></div>`;
  return shell({ title: 'Spenticals Forgot Password', body, extraCss: CSS });
}
module.exports = { buildProfile, buildDialog, buildOtp, buildForgot, CSS, pair, topnav, cdBtn, banner429 };
