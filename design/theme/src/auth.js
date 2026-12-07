'use strict';
// UX-THEME-4: Register / Login (all states, both themes).
const { shell, ic } = require('./lib');

const MARK = `<svg width="32" height="32" viewBox="0 0 64 64" fill="none" aria-hidden="true"><rect width="64" height="64" rx="16" fill="#6C2EFA"/><path d="M12 46 L12 30 Q12 26 16 24 L24 20 Q26 19 26 21 L26 46" fill="#A78BFA" opacity="0.5"/><path d="M26 46 L26 22 Q26 18 30 18 L32 18 Q36 18 36 22 L36 46" fill="#A78BFA" opacity="0.75"/><path d="M36 46 L36 14 Q36 10 40 10 L44 10 Q48 10 48 14 L48 46" fill="#fff"/><line x1="8" y1="46" x2="52" y2="46" stroke="#fff" stroke-width="2.5" stroke-linecap="round"/><path d="M40 6 L48 6 L48 14" fill="none" stroke="#F59E0B" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><circle cx="40" cy="6" r="2.5" fill="#F59E0B"/></svg>`;
const logo = `<div class="logo">${MARK}<span class="wm"><span>Spent</span><span class="me">icals</span></span></div>`;

const field = ({ label, ph, value, icon, state = '', msg = '', trailing = '', password = false }) => `<div class="fld"><span class="label">${label}</span>
  <span class="in ${state}">${icon ? `<span aria-hidden="true">${ic(icon)}</span>` : ''}${value ? `<span class="val">${password ? '••••••••••' : value}</span>` : `<span class="ph">${ph}</span>`}${trailing}</span>
  ${msg ? `<span class="msg" role="alert">${ic('error')}<span>${msg}</span></span>` : ''}</div>`;
const eye = (off) => `<span class="eye" role="button" aria-label="${off ? 'Hide password' : 'Show password'}">${ic('eye')}</span>`;

const STRENGTH = {
  required: ['Required', 0.05, 'neutral'], short: ['Too short', 0.2, 'danger'], weak: ['Weak', 0.4, 'danger'], good: ['Good', 0.7, 'amber'], strong: ['Strong', 1, 'success'],
};
const strength = (k) => { const [l, v, c] = STRENGTH[k]; return `<div class="str"><div class="row"><span class="caption">Password strength</span><span class="sl ${c}">${l}</span></div><div class="prog"><i class="${c}" style="width:${v * 100}%"></i></div></div>`; };

const errBanner = (m) => `<div class="eb" role="alert">${ic('error')}<span>${m}</span></div>`;
const offline = (retrying) => `<div class="banner" role="status" aria-live="polite">${ic('cloudoff')}<span style="flex:1">Can't reach the server. Your session is kept — retry when you're back online.</span><button class="retry" ${retrying ? 'disabled' : ''}>${retrying ? 'Retrying...' : 'Retry'}</button></div>`;
const lockBanner = (n) => `<div class="banner lock" role="alert">${ic('timer')}<span style="flex:1"><b>Too many failed login attempts.</b><br>Try again in ${n} minutes.</span></div>`;

// button variants
const btn = (label, cls = 'primary', extra = '') => `<button class="bm-btn ${cls}" ${extra}>${label}</button>`;

function screen({ mode = 'login', theme, ts = 1, top = '', banner = '', fields = null, button = null, strengthKey = null, wide = false, bare = false }) {
  const login = mode === 'login';
  const f = fields || (login
    ? field({ label: 'Email or phone', ph: 'you@example.com', icon: 'mail' }) + field({ label: 'Password', ph: '••••••••', icon: 'lock', trailing: eye() })
    : field({ label: 'Full name', ph: 'Your full name', icon: 'person' }) + field({ label: 'Email address', ph: 'you@example.com', icon: 'mail' }) + field({ label: 'Phone number', ph: '9876543210', icon: 'phone' }) + field({ label: 'Password', ph: '••••••••', icon: 'lock', trailing: eye() }));
  const b = button || btn(login ? 'Log In' : 'Create Account');
  return `<div class="${bare ? 'authbare' : 'frame'} anim authf ${wide ? 'wide' : ''}" ${bare ? '' : `data-theme="${theme}"`} style="--ts:${ts}">
  <div class="auth">
    ${logo}${top}
    <h1 class="t-page" style="margin:28px 0 0">${login ? 'Welcome back' : 'Create account'}</h1>
    <p class="caption" style="margin:4px 0 24px">${login ? 'Log in with your registered email or phone' : 'Join thousands managing money smarter'}</p>
    <div class="fields">${f}</div>
    ${strengthKey ? strength(strengthKey) : ''}
    ${banner ? `<div style="margin-top:16px">${banner}</div>` : ''}
    <div style="margin-top:20px">${b}</div>
    ${login ? btn('Forgot Password', 'ghost') : '<p class="caption" style="text-align:center;margin:8px 0 0">By registering, you agree to our <a class="lnk" href="#">Terms</a> &amp; <a class="lnk" href="#">Privacy Policy</a></p>'}
    <div style="text-align:center;margin-top:8px"><a class="lnk big" href="#">${login ? 'Need an account? Register' : 'Already have an account? Log in'}</a></div>
    <div style="text-align:center"><a class="lnk2" href="#">Use OTP instead</a></div>
  </div></div>`;
}

const CSS = `
.auth { padding: 20px; }
.logo { display: flex; align-items: center; gap: 10px; }
.logo .wm { font-size: calc(var(--ts) * 18px); font-weight: 800; color: var(--textPrimary); }
.logo .me { color: var(--logoMe); }
[data-theme="dark"], [data-theme="darkA11y"] { --logoMe: var(--accent); }
[data-theme="light"] { --logoMe: #6C2EFA; } /* brand-logo sheet, light lockup: BmLogo is on the allow-list */
.fields { display: grid; gap: 14px; }
.fld .val { flex: 1; }
.fld .in { position: relative; }
.fld .in .ph, .fld .in .val { flex: 1; }
.eye { margin-left: auto; width: 48px; height: 48px; margin-right: -14px; display: grid; place-items: center; color: var(--textSecondary); }
.eye svg { width: 20px; height: 20px; }
.fld .in:has(.eye) svg { color: inherit; }
.fld .in > span:first-child svg { color: var(--textTertiary); }
.str { margin-top: 12px; } .str .row { display: flex; justify-content: space-between; margin-bottom: 6px; }
.str .sl { font-size: calc(var(--ts) * 12px); font-weight: 800; }
.str .sl.neutral { color: var(--textTertiary); } .str .sl.danger { color: var(--dangerText); } .str .sl.amber { color: var(--amberText); } .str .sl.success { color: var(--successText); }
.prog { background: var(--field); } .prog i.neutral { background: var(--textTertiary); }
.eb { display: flex; gap: 10px; align-items: flex-start; padding: 12px; border-radius: var(--r-md); background: color-mix(in srgb, var(--danger) 12%, transparent); border: 1px solid color-mix(in srgb, var(--danger) 35%, transparent); color: var(--dangerText); font-size: calc(var(--ts) * 13px); line-height: 1.35; font-weight: 700; }
.eb svg { width: 20px; height: 20px; flex: none; }
.banner.lock { align-items: flex-start; } .banner.lock b { font-weight: 800; }
.lnk { color: var(--accentText); text-decoration: none; font-weight: 700; } .lnk.big { display: inline-flex; align-items: center; min-height: 48px; padding: 0 12px; }
.lnk2 { color: var(--textSecondary); display: inline-flex; align-items: center; min-height: 48px; padding: 0 12px; font-size: calc(var(--ts) * 14px); font-weight: 500; text-decoration: none; }
.bm-btn.locked { background: var(--field); border-color: var(--borderStrong); color: var(--textSecondary); cursor: not-allowed; }
.bm-btn.locked svg { width: 18px; height: 18px; } .bm-btn .cd { font-variant-numeric: tabular-nums; }
.bm-btn.busy { background: var(--brand); color: var(--onBrand); cursor: progress; }
.fld .in.focused { box-shadow: none; }
.authf.wide { width: 100%; }
.authbare { color: var(--textPrimary); font-size: calc(var(--ts) * 14px); }
.wideframe .auth { width: 100%; max-width: 560px; margin: 0 auto; }
.wideframe { min-height: 760px; height: auto; display: block; }
.wideframe .wcol { margin: 0 auto; height: 100%; min-height: 758px; }
`;

function build() {
  const U = 'priya.sharma@example.com';
  const pair = (fn) => `<div class="pair">${['dark', 'light'].map((t) => `<div>${fn(t)}<p class="cap">${t === 'dark' ? 'Dark' : 'Light'}</p></div>`).join('')}</div>`;
  const regDefault = (t) => screen({ mode: 'register', theme: t, strengthKey: 'required' });
  const regError = (t) => screen({
    mode: 'register', theme: t, strengthKey: 'weak',
    fields: field({ label: 'Full name', ph: '', value: 'Priya Sharma', icon: 'person' }) + field({ label: 'Email address', ph: '', value: U, icon: 'mail', state: 'error', msg: 'Enter a valid email address.' }) + field({ label: 'Phone number', ph: '', value: '98765 43210', icon: 'phone' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, state: 'error', trailing: eye(), msg: 'Password must be between 8 and 100 characters.' }),
    banner: errBanner('Password must be between 8 and 100 characters.'),
  });
  const regLoading = (t) => screen({
    mode: 'register', theme: t, strengthKey: 'strong',
    fields: field({ label: 'Full name', ph: '', value: 'Priya Sharma', icon: 'person', state: 'disabled' }) + field({ label: 'Email address', ph: '', value: U, icon: 'mail', state: 'disabled' }) + field({ label: 'Phone number', ph: '', value: '98765 43210', icon: 'phone', state: 'disabled' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, state: 'disabled', trailing: eye() }),
    button: btn('Please wait...', 'busy loading', 'aria-busy="true"'),
  });
  const logDefault = (t) => screen({ theme: t, fields: field({ label: 'Email or phone', ph: '', value: U, icon: 'mail', state: 'focused' }) + field({ label: 'Password', ph: '••••••••', icon: 'lock', trailing: eye() }) });
  const logError = (t) => screen({
    theme: t, fields: field({ label: 'Email or phone', ph: '', value: U, icon: 'mail', state: 'error' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, state: 'error', trailing: eye() }),
    banner: errBanner('Invalid email, phone or password.'),
  });
  const lockButton = btn(`${ic('timer')}<span>Try again in <span class="cd">14:32</span></span>`, 'locked', 'aria-disabled="true" aria-label="Log in. Try again in 14 minutes"');
  const logLock = (t, ts = 1) => screen({
    theme: t, ts, banner: lockBanner(15),
    fields: field({ label: 'Email or phone', ph: '', value: U, icon: 'mail' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, trailing: eye() }),
    button: lockButton,
  });
  const logOffline = (t, retrying) => screen({ theme: t, top: `<div style="margin-top:20px">${offline(retrying)}</div>` });
  const wideLock = (t) => `<div class="wideframe anim" data-theme="${t}"><div class="wcol">${screen({ theme: t, bare: true, banner: lockBanner(15), fields: field({ label: 'Email or phone', ph: '', value: U, icon: 'mail' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, trailing: eye() }), button: lockButton })}</div></div>`;

  const body = `<div class="doc">
  <nav class="top"><a href="index.html">Index</a> <a href="ux-theme-1-tokens.html">UX-THEME-1</a> <a href="ux-theme-7-home.html">UX-THEME-7</a> <a href="notes-ux-theme-4.md">notes</a></nav>
  <h1>UX-THEME-4: Register / Login <span class="badge">v1 - In review</span></h1>
  <p class="lead">One screen, two modes (<code>BmScreen</code>, page base <code>surface</code>, content scrolls, padding 20). Light is the exact counterpart of dark: same layout, spacing, radii and type; only roles change. Dark frames show today's dark values (the separate dark a11y v1.1 commit, see UX-THEME-1, changes input border, caption and focus only); the page introduces no new colour. Amounts are not shown here; currency does not appear on this page.</p>

  <h2>1. Register</h2>
  <h3>Default (empty), password strength "Required"</h3>${pair(regDefault)}
  <h3>Inline errors: field messages + error banner, strength "Weak"</h3>
  <p>Each invalid field gets a <code>danger</code> border (1 px) and an inline <code>dangerText</code> message with an error icon (never colour alone). The form-level banner (<code>_AuthErrorBanner</code>) repeats the first server/client message. Both are <code>role=alert</code>.</p>${pair(regError)}
  <h3>Loading ("Please wait...")</h3><p>Fields disabled (50 % opacity), button keeps the brand fill with a spinner and stays announced as busy; no layout shift.</p>${pair(regLoading)}

  <h2>2. Login</h2>
  <h3>Default with a focused field</h3>${pair(logDefault)}
  <h3>Wrong credentials (inline errors + banner; nothing cleared)</h3>${pair(logError)}
  <h3>Login lockout (BE-042): banner + disabled button with countdown</h3>
  <p>On HTTP 429 the server message is shown in a <code>warningContainer</code> banner (a throttle is not an error, so it is amber, not red), the typed identifier and password are kept, and the Log In button becomes a disabled "Try again in 14:32" (<code>Retry-After</code> parsed, mm:ss, tabular digits). The button uses <code>field</code> fill + <code>borderStrong</code> border + <code>textSecondary</code> label + timer icon: visibly different and not colour-only. Screen readers: the banner is announced once (<code>liveRegion</code>); the countdown is NOT announced every second: the button semantics label is "Log in. Try again in N minutes" updated once per minute, plus "You can try logging in again" announced (polite) when it re-enables and the button returns to <code>primary</code>. The same component is reused by the OTP resend countdown (UX-THEME-5). 429 is never treated as offline and never clears the session.</p>${pair((t) => logLock(t))}
  <h3>Offline at startup (session kept): banner + Retry, and retrying</h3>
  <div class="pair">${['dark', 'light'].map((t) => `<div>${logOffline(t, false)}<p class="cap">${t}: Retry</p></div>`).join('')}${['dark', 'light'].map((t) => `<div>${logOffline(t, true)}<p class="cap">${t}: Retrying... (button disabled, label changes)</p></div>`).join('')}</div>

  <h2>3. Large text (scale 1.3) and wide screens</h2>
  <p>At 1.3 the lockout screen scrolls; labels, banner and countdown wrap; buttons grow (min height 48, no fixed heights).</p>
  <div class="pair"><div>${logLock('light', 1.3)}<p class="cap">Light, text scale 1.3, lockout</p></div><div>${logLock('dark', 1.3)}<p class="cap">Dark, text scale 1.3, lockout</p></div></div>
  <p>Wide (1024): the content sits in the 560 px app column (<code>BmLayout.maxContentWidth</code>) on <code>background</code>; the form is left as one column, full column width minus 40 px padding.</p>
  <div class="pair one"><div>${wideLock('dark')}<p class="cap" style="max-width:none">Dark 1024</p></div><div>${wideLock('light')}<p class="cap" style="max-width:none">Light 1024</p></div></div>

  <h2>4. Redlines and roles</h2>
  <div class="scroll"><table class="t"><thead><tr><th>Element</th><th>Spec</th></tr></thead><tbody>
  <tr><td>Logo</td><td><code>BmLogo</code>: asset mark 32 px (unchanged), "Spent" <code>textPrimary</code> 18/800, "icals" lavender in dark, brand #6C2EFA in light (brand-logo sheet light lockup; BmLogo stays on the colour allow-list)</td></tr>
  <tr><td>Title / caption</td><td>pageTitle 22/800 <code>textPrimary</code>, 28 above; caption 12 <code>textTertiary</code>, 4 below, 24 gap to the form; fields 14 apart</td></tr>
  <tr><td>Field</td><td><code>BmTextField</code>: label 12/500 <code>textSecondary</code>, 6 gap, min height 48, radius 12, fill <code>field</code>, 1 px <code>borderStrong</code>; focused <code>brand</code> 1.2 px (dark v1.1: <code>focusRing</code> 2 px); error <code>danger</code> 1 px + message 12 <code>dangerText</code> + 14 px icon; hint/icon <code>textTertiary</code>; disabled 50 %; show/hide password button 48 x 48, <code>textSecondary</code></td></tr>
  <tr><td>Strength meter</td><td>bar 6 px on <code>field</code>; fill and label colour per state: Required <code>textTertiary</code>, Too short / Weak <code>danger</code> / <code>dangerText</code>, Good <code>amber</code> / <code>amberText</code>, Strong <code>success</code> / <code>successText</code>; label 12/800</td></tr>
  <tr><td>Error banner</td><td>fill <code>danger</code> 12 %, 1 px <code>danger</code> 35 %, radius 12, padding 12, icon 20 + text 13/700 <code>dangerText</code> (6.2:1 light, 8.5:1 dark)</td></tr>
  <tr><td>Lockout banner</td><td><code>warningContainer</code>, 1 px <code>amberText</code>, icon <code>timer</code> 20 <code>amberText</code>, text 13 <code>onWarningContainer</code>, first line 800</td></tr>
  <tr><td>Offline banner</td><td>as UX-THEME-1 (existing): <code>warningContainer</code>, border/icon/Retry <code>amberText</code>, message <code>onWarningContainer</code>; Retry target 48 x 48</td></tr>
  <tr><td>Buttons</td><td>primary <code>brand</code> / <code>onBrand</code> 14/700, radius 14, min 48; ghost label <code>textSecondary</code>; locked: <code>field</code> + <code>borderStrong</code> + <code>textSecondary</code>; busy: primary + spinner</td></tr>
  <tr><td>Links</td><td>"Need an account? Register", Terms, Privacy: <code>accentText</code> 700 (dark lavender, light #5B21D9 7.9:1); "Use OTP instead" <code>textSecondary</code>; tap target 48 high</td></tr>
  </tbody></table></div>
</div>`;
  return shell({ title: 'Spenticals Register and Login', body, extraCss: CSS });
}
module.exports = { build, CSS, field, eye, errBanner, lockBanner, offline, strength, btn, logo };
