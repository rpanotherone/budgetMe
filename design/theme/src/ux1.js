'use strict';
const { shell, ic, hexOf, swatch, escape, C, roles } = require('./lib');
const { sample } = require('./sample');
const V = require('./v11');

const res = C.run();
const isNew = (u) => u.startsWith('NEW ROLE');

function roleTable() {
  const rows = roles.map(([n, d, l, der, use]) => `<tr>
  <td><code>${n}</code> ${isNew(use) ? '<span class="badge new">new role</span>' : ''}</td>
  <td>${swatch(d)} <span class="num">${escape(d)}</span></td>
  <td>${swatch(l)} <span class="num">${escape(l)}</span> ${der ? '<span class="badge derived">derived</span>' : ''}</td>
  <td>${escape(use.replace(/^NEW ROLE \(proposed\): /, ''))}</td></tr>`).join('\n');
  return `<div class="scroll"><table class="t"><thead><tr><th>Role (CSS var / BmColors field)</th><th>Dark (= today)</th><th>Light</th><th>Used for</th></tr></thead><tbody>${rows}</tbody></table></div>`;
}

const SURF = [['page', 'page (surface)'], ['card', 'card'], ['cardHigh', 'cardHigh'], ['raised', 'raised (surfaceHigh)'], ['field', 'field'], ['gradStart', 'gradient start']];
const TXT = ['textPrimary', 'textSecondary', 'textTertiary', 'accentText', 'amberText', 'successText', 'dangerText'];
function matrix(theme) {
  const head = `<tr><th>Text role</th>${SURF.map(([, l]) => `<th>${l}</th>`).join('')}</tr>`;
  const body = TXT.map((r) => {
    const cells = SURF.map(([b]) => {
      const x = res[theme].find((k) => k.fgRole === r && k.bg === b && k.kind === 'text' && k.group !== 'Pills' && k.group !== 'Nav');
      if (!x) return '<td>-</td>';
      const bgc = x.bgHex, fgc = x.fgHex;
      return `<td style="background:${bgc};color:${fgc};font-weight:700;font-variant-numeric:tabular-nums">Aa ${x.ratio.toFixed(1)}${x.pass ? '' : ' !'}</td>`;
    }).join('');
    return `<tr><td><code>${r}</code></td>${cells}</tr>`;
  }).join('');
  return `<div class="scroll"><table class="t"><thead>${head}</thead><tbody>${body}</tbody></table></div>`;
}

function fullTable(theme) {
  let last = '';
  const rows = res[theme].map((r) => {
    const g = r.group !== last ? `<tr><th colspan="7" style="background:#E6DFF6">${r.group}</th></tr>` : '';
    last = r.group;
    const status = r.pass ? '<span class="chip-ok">PASS</span>' : (theme === 'dark' ? '<span class="chip-bad">FINDING</span>' : '<span class="chip-bad">FAIL</span>');
    return `${g}<tr><td><code>${r.fgRole}</code> <span class="num">${r.fgHex}</span></td><td>${escape(r.bgLabel)} <span class="num">${r.bgHex}</span></td><td class="num">${r.ratio.toFixed(2)} : 1</td><td class="num">${r.min}</td><td>${status}</td><td>${r.kind}</td><td>${escape(r.note)}</td></tr>`;
  }).join('');
  return `<div class="scroll"><table class="t"><thead><tr><th>Foreground</th><th>Background (composited)</th><th>Ratio</th><th>Min</th><th>Result</th><th>Kind</th><th>Where</th></tr></thead><tbody>${rows}</tbody></table></div>`;
}

function findings() {
  const uniq = res.findings.filter((f) => !f.pass && f.id);
  const byId = {};
  uniq.forEach((f) => { (byId[f.id] = byId[f.id] || []).push(f); });
  const text = {
    'D-1': ['Input, OTP-box and outlined-button boundaries (12 % white) are 1.4:1 against the page', 'WCAG 1.4.11 asks 3:1 for the boundary that identifies an input. The light theme passes (borderStrong #837CA0, 3.2-3.7:1). Dark is left unchanged (role value = today). Proposed fix, needs a decision: dark borderStrong = rgba(255,255,255,0.38) (min alpha for 3:1 is 0.34-0.35).'],
    'D-2': ['BmBottomNav active label and icon use brand #6C2EFA on #251840 = 2.66:1 (10 px text)', 'Fails text 4.5:1 and icon 3:1. Light is fine (brand on white 6.2:1). Proposed dark fix: active = accentText #A78BFA (6.0:1); the icon/label weight and the label already differ, so no new cue is needed.'],
    'D-3': ['Focused text-field border (brand 1.2 px) on the field fill = 2.25:1', 'Below 3:1 on dark. Proposed: dark focused border = accentText (6:1) or add the focusRing halo. Light: brand on field 5.1:1 passes.'],
    'D-4': ['BmPill(color: danger) and BmPill(color: success) paint their text in the fill colour (#EF4444 3.2:1, #10B981 4.4:1 on the 18 % tint)', 'Proposed (both themes): pill text = the matching *Text role (dangerText #FCA5A5 6.4:1, successText #6EE7B7 7.3:1 in dark). Light already specifies *Text roles. Amber (4.9:1) and accent (lavender text 4.0:1 on its tint, see matrix) are borderline: accent pill is 3.99:1 in dark.'],
    'D-5': ['textTertiary (45 % white) is 3.6-4.3:1 on cards, selected rows, fields-on-cards and the nav; it is 4.46:1 even on the page', 'Captions/hints are 10-12 px, so 4.5:1 applies. Minimum white alpha that passes everywhere is 0.55 (fieldOnCard); proposal 0.58. Light textTertiary #59527A passes everywhere (4.8:1+). Needs an owner decision because it changes dark pixels.'],
    'D-6': ['brand #6C2EFA is 2.9:1 on the page and 2.0-2.7:1 on cards/raised surfaces', 'Fine as a fill next to text (button, FAB), not as text, and not as a lone icon/graphic on dark surfaces. Rule in the notes: in dark use accentText/accent for coloured text and icons. (3.15:1 against midnight, as the CTO computed, is the best case.)'],
  };
  return Object.keys(text).map((id) => {
    const rows = (byId[id] || []).map((f) => `<li><code>${f.fgRole}</code> ${f.fgHex} on ${escape(f.bgLabel)} ${f.bgHex}: <b>${f.ratio.toFixed(2)}:1</b> (min ${f.min})</li>`).join('');
    return `<li><b>${id}.</b> ${text[id][0]}.<br><span class="lead">${text[id][1]}</span><ul>${rows}</ul></li>`;
  }).join('');
}

function build() {
  const body = `
<div class="doc">
  <nav class="top"><a href="index.html">Index</a> <a href="ux-theme-2-toggle.html">UX-THEME-2 Toggle</a> <a href="tokens.md">tokens.md</a> <a href="notes.md">notes.md</a></nav>
  <h1>UX-THEME-1: Tokens and palette sheet <span class="badge">v1 - In review</span></h1>
  <p class="lead">Dark = the shipped theme (values taken from <code>app_colors.dart</code>, unchanged). Light = the designed counterpart. Every colour in this page is a CSS variable named exactly as its role, scoped by <code>[data-theme="dark|light"]</code>, so the Frontend Dev can copy values straight into <code>BmColors.dark / BmColors.light</code>.
  No brand hex was changed (#6C2EFA, #0F0A1E, #F59E0B, #A78BFA). Light-theme text and graphic shades that would fail AA are <em>derived</em> and labelled. Contrast numbers are computed by <code>contrast.js</code> (WCAG 2.x relative luminance, alpha colours composited over the real background first).</p>
  <p><b>Result:</b> light theme ${res.light.length} checked pairs, <b>${res.light.filter((r) => !r.pass).length} failures</b>. Dark theme: ${res.dark.filter((r) => !r.pass).length} pairs below AA, all of them in colours that exist today; they are listed as findings D-1..D-6 and are not changed here.</p>

  <h2>1. Role table (27 roles from the brief + 5 proposed)</h2>
  <p>New roles are marked <span class="badge new">new role</span> and justified: <code>focusRing</code> (brand is only 2.6-3.1:1 on dark surfaces, so keyboard focus needs its own colour; dark has no custom focus ring today so no pixel changes), <code>warningContainer</code> + <code>onWarningContainer</code> (the offline banner uses raw #3B2F0B / #FDE68A today), <code>brandContainer</code> + <code>brandContainerBorder</code> (Home summary card is brand at 30 % / 40 % alpha; the same alpha under dark text fails AA in light, so light needs a weaker tint of the same brand hex). <code>chartPalette</code> stays reserved (modules 6/9).</p>
  ${roleTable()}

  <h2>2. Layers (how the roles stack)</h2>
  <p>Dark gets depth from translucent white veils; light gets depth from opaque white + <code>border</code> + a purple-tinted <code>shadow</code>. Light never uses pure white as a page background: white appears only on raised surfaces (<code>surfaceHigh</code>, nav, sheets, dialogs) and cards.</p>
  <div class="pair">${['dark', 'light'].map((t) => `
    <div><div class="frame" data-theme="${t}" style="padding:0;border-radius:18px">
      <div style="background:var(--background);padding:14px;color:var(--textTertiary);font-size:11px">background (web body, letterbox outside the app container)
        <div style="background:var(--surface);border:1px solid var(--border);border-radius:12px;padding:12px;margin-top:8px">
          <div style="font-size:11px">surface (page base)</div>
          <div class="bm-card" style="margin-top:8px"><div style="font-size:11px;color:var(--textTertiary)">card + border + shadow</div>
            <div class="fld" style="margin-top:8px"><span class="in"><span class="ph">field + borderStrong</span></span></div>
            <div style="display:flex;gap:8px;margin-top:8px"><div class="bm-card high" style="flex:1;font-size:11px;color:var(--textSecondary)">cardHigh (selected / pressed)</div></div>
          </div>
        </div>
        <div style="background:var(--surfaceHigh);border-top:1px solid var(--border);margin:8px -14px -14px;padding:12px 14px;font-size:11px;box-shadow:0 -6px 18px var(--shadow)">surfaceHigh (nav, sheet, dialog): raised</div>
      </div></div><p class="cap">${t === 'dark' ? 'Dark (unchanged)' : 'Light'}</p></div>`).join('')}</div>

  <h2>3. Component sheet in both themes (390 px)</h2>
  <p>Same components, radii (<code>AppRadius</code> 8/10/12/14/18), spacing (<code>AppSpacing</code>) and type scale as dark. Amounts use the rupee sign and Indian grouping (the app currently prints "Rs"; this design follows the owner decision for the rupee sign). Dark pills still show today's rendering rule via the roles (text = *Text role); see finding D-4.</p>
  <div class="pair">
    <div>${sample('dark')}<p class="cap">Dark (unchanged values)</p></div>
    <div>${sample('light')}<p class="cap">Light</p></div>
  </div>

  <h2>4. Key text pairs at a glance</h2>
  <p>Cell = sample text in that colour on that background and the computed ratio (4.5 needed). A trailing "!" marks a miss.</p>
  <div class="pair wide"><div><h3>Dark</h3>${matrix('dark')}</div><div><h3>Light</h3>${matrix('light')}</div></div>

  <h2 id="v11">4b. Dark a11y v1.1 (CTO-approved D-1..D-5; D-7 proposed)</h2>
  <p>New column in <code>roles.js</code> (<code>darkA11yOverrides</code>), <code>tokens.md</code> and below. Brand hexes untouched; every other dark role keeps today's value. These fixes ship as a separate commit after v1.1 approval; the light implementation does not wait for them.</p>
  <ul>
    <li><b>D-1</b> dark <code>borderStrong</code> = white 38 % (was equal to border, 12 %). <b>D-2</b> bottom-nav active = <code>accentText</code>. <b>D-3</b> focused field border = <code>focusRing</code>, 2 px. <b>D-4</b> dark pill text = <code>dangerText</code> / <code>successText</code>.</li>
    <li><b>D-5 deviates from the approved 55 %:</b> dark <code>textTertiary</code> = white <b>58 %</b>. At 55 % the worst case (Home summary card on the gradient start) is 4.48:1, just under 4.5; at 58 % all 13 checked surfaces are 4.83:1 or better. Please confirm 58 %.</li>
    <li><b>D-7 (new): dark accent pill</b> (<code>accentText</code> #A78BFA on accent 18 % over card) is 3.99:1 today (3.44 on cardHigh, 3.86 on the summary card). Proposed fix with no new colour: the pill label is <code>textPrimary</code> (10.9:1) and only the icon stays lavender. Light is unchanged (accentText #5B21D9 passes everywhere). Alternative: a derived lavender text #C4B5FD (5.1:1+) but that needs one more role; not recommended.</li>
  </ul>
  ${V.baHtml()}
  <p>Before and after, same content (focus, OTP box, pills, caption, summary card, nav):</p>
  <div class="pair">${V.cmpFrame('dark', 'BEFORE: dark today')}${V.cmpFrame('darkA11y', 'AFTER: dark a11y v1.1')}</div>
  <p class="cap" style="max-width:none">v1.1 re-run: <b>${res.darkA11y.length} pairs, ${res.darkA11y.filter((r) => !r.pass).length} failures</b> (<code>node design/theme/contrast.js</code>, section DARKA11Y). Rule outside the table: brand #6C2EFA is a fill with <code>onBrand</code> text in dark, never text or a lone icon (D-6).</p>

  <h2>5. Findings in the existing dark theme (reported, not changed)</h2>
  <ol>${findings()}</ol>
  <p>Fix proposals for dark are optional and need CTO/owner approval because they change dark pixels. The Frontend Dev keeps dark pixel-identical by default.</p>

  <h2>6. Derived colours and owner visibility</h2>
  <ul>
    <li><b>OWNER DECISION PENDING (default: keep brand hex, add derived shades)</b> - amber. Brand #F59E0B is 2.0:1 on the light page, so in light the <code>amber</code> fill role is the derived #C2620A (3.5:1+) and text is <code>amberText</code> #92400E. The brand amber is kept in the logo mark and everywhere the surface is dark. The CTO's suggested #B45309 for amber text passes on white (5.0) but not on cardHigh (4.25) or on its own pill tint (3.9), so #92400E is used (7.1 / 6.0 / 5.3).</li>
    <li><b>OWNER DECISION PENDING (default: keep brand hex, add derived shades)</b> - lavender. #A78BFA is 2.7:1 on white: it stays as a fill / tint / logo colour; text is <code>accentText</code> #5B21D9 (derived, 7.9:1 on white). The CTO's note that brand #6C2EFA works as light text is true (6.2:1) but it fails (4.1:1) on the lavender pill tint over the Profile header gradient, hence the deeper derived violet.</li>
    <li>success #10B981 (2.5:1 on white) and its text companion are derived in light: #059669 / #065F46. danger #EF4444 is unchanged (3.2-3.8:1 on every light surface); its text is #A31B1B.</li>
    <li>Light <code>textSecondary</code> #4A4466 and <code>textTertiary</code> #59527A are derived neutrals (violet-tinted, not pure grey); textTertiary is darker than a literal "45 %" because of 10-12 px captions.</li>
    <li>Brand wordmark: "Spent" in <code>textPrimary</code>, "icals" lavender in dark and brand #6C2EFA in light, exactly as in the brand-logo sheet's light lockup. Mark = asset SVG, unchanged in both themes.</li>
  </ul>

  <h2>7. Raw colours in the code and where they go</h2>
  <div class="scroll"><table class="t"><thead><tr><th>Raw value today</th><th>Where</th><th>Role</th></tr></thead><tbody>
    <tr><td>#2A0F6E</td><td>BmScreen gradient, Home/Profile header gradients</td><td><code>backgroundGradientStart</code></td></tr>
    <tr><td>#FCD34D (x10), 0x99FCD34D, 0x33F59E0B</td><td>warning icons/text (home, sync, forgot password, register)</td><td><code>amberText</code> (icon fills at alpha derive from <code>amber</code>)</td></tr>
    <tr><td>#FCA5A5 (x9)</td><td>danger button label, Change Password tile icon</td><td><code>dangerText</code></td></tr>
    <tr><td>#6EE7B7 (x5)</td><td>Biometric tile icon, success text</td><td><code>successText</code></td></tr>
    <tr><td>#3B2F0B, #FDE68A</td><td>offline banner fill / message</td><td><code>warningContainer</code>, <code>onWarningContainer</code> (new)</td></tr>
    <tr><td>brand @30 % / @40 %</td><td>Home summary card</td><td><code>brandContainer</code>, <code>brandContainerBorder</code> (new)</td></tr>
    <tr><td>white @10 % / @12 %</td><td>step indicator off-state, progress track</td><td><code>field</code> / <code>border</code></td></tr>
    <tr><td>black @22 %</td><td>MasterToggle track</td><td><code>field</code></td></tr>
    <tr><td>Colors.white on brand</td><td>buttons, FAB, selected toggle, switch thumb</td><td><code>onBrand</code></td></tr>
    <tr><td>#93C5FD (x4), #3B82F6, #EC4899, #8B5CF6, #06B6D4, #64748B</td><td>category / chart icon colours (utilities, investments, icon manager)</td><td><code>chartPalette</code> (reserved) - data colours; light variants proposed with UX-THEME-8/10/13 (blue-300 is 1.8:1 on white)</td></tr>
  </tbody></table></div>

  <h2>8. Web chrome</h2>
  <p><code>&lt;meta name="theme-color"&gt;</code> and the body background before Flutter paints: dark <b>#0F0A1E</b> (<code>background</code>), light <b>#F4F0FF</b> (<code>background</code>); <code>color-scheme</code> = dark / light. On wide screens the area outside the app's max-width container uses <code>background</code>; the container itself is <code>surface</code> with a 1 px <code>border</code> each side.</p>

  <h2>9. Full contrast tables</h2>
  <p>Formula: L = 0.2126 R + 0.7152 G + 0.0722 B (linearised sRGB); ratio = (L<sub>light</sub>+0.05)/(L<sub>dark</sub>+0.05). Alpha colours are composited (source-over) over the stated stack: <i>page</i> = surface; <i>card</i> = surface + card; <i>cardHigh</i> = surface + cardHigh; <i>raised</i> = surfaceHigh; <i>field</i> = surface + field; <i>fieldOnCard</i> = surface + card + field; <i>X@18% over card</i> = surface + card + role at 18 %. Run <code>node design/theme/contrast.js</code> to reproduce.</p>
  <details><summary><b>Light: ${res.light.length} pairs, ${res.light.filter((r) => !r.pass).length} failures</b></summary>${fullTable('light')}</details>
  <details><summary><b>Dark: ${res.dark.length} pairs, ${res.dark.filter((r) => !r.pass).length} findings</b></summary>${fullTable('dark')}</details>
</div>`;
  return shell({ title: 'Spenticals Theme Tokens', body });
}
module.exports = { build, res };
