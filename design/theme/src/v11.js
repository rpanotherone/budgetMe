'use strict';
// Dark a11y v1.1: before/after table and comparison frames (used by ux1.js and build.js).
const C = require('../contrast');
const { ic } = require('./lib');

const E = (theme, fgRole, bg, kind, bgStack) => C.evalCheck(theme, { fgRole, bg, kind, ...(bgStack ? { bgStack, bgLabel: 'tint' } : {}) });
const BA = [
  ['D-1', 'Input boundary', 'border to borderStrong (white 12% to 38%), vs page', E('dark', 'border', 'page', 'ui'), E('darkA11y', 'borderStrong', 'page', 'ui')],
  ['D-1', 'OTP box boundary', 'same, vs card', E('dark', 'border', 'card', 'ui'), E('darkA11y', 'borderStrong', 'card', 'ui')],
  ['D-2', 'Bottom nav active label (10 px)', 'brand to accentText on surfaceHigh', E('dark', 'brand', 'raised', 'text'), E('darkA11y', 'accentText', 'raised', 'text')],
  ['D-3', 'Focused field border', 'brand 1.2 px to focusRing 2 px, vs field', E('dark', 'brand', 'field', 'ui'), E('darkA11y', 'focusRing', 'field', 'ui')],
  ['D-4', 'Danger pill text', 'danger to dangerText, on its 18% tint', E('dark', 'danger', null, 'text', C.tint('danger', 'card')), E('darkA11y', 'dangerText', null, 'text', C.tint('danger', 'card'))],
  ['D-4', 'Success pill text', 'success to successText, on its 18% tint', E('dark', 'success', null, 'text', C.tint('success', 'card')), E('darkA11y', 'successText', null, 'text', C.tint('success', 'card'))],
  ['D-7', 'Accent pill text (new finding)', 'accentText to textPrimary label (icon stays lavender)', E('dark', 'accentText', null, 'text', C.tint('accent', 'card')), E('darkA11y', 'textPrimary', null, 'text', C.tint('accent', 'card'))],
  ['D-5', 'Caption on card', 'textTertiary white 45% to 58%', E('dark', 'textTertiary', 'card', 'text'), E('darkA11y', 'textTertiary', 'card', 'text')],
  ['D-5', 'Placeholder on field inside a card', 'same', E('dark', 'textTertiary', 'fieldOnCard', 'text'), E('darkA11y', 'textTertiary', 'fieldOnCard', 'text')],
  ['D-5', 'Summary-card caption', 'same, on brandContainer over page', E('dark', 'textTertiary', 'summary', 'text'), E('darkA11y', 'textTertiary', 'summary', 'text')],
  ['D-5', 'Summary-card caption, worst case', 'same, over the gradient start', E('dark', 'textTertiary', 'summaryOnGrad', 'text'), E('darkA11y', 'textTertiary', 'summaryOnGrad', 'text')],
];

function baHtml() {
  const chip = (x) => `<span class="${x.pass ? 'chip-ok' : 'chip-bad'}">${x.ratio.toFixed(2)}:1</span>`;
  return '<div class="scroll"><table class="t"><thead><tr><th>ID</th><th>Element</th><th>Change</th><th>Before (today)</th><th>After (v1.1)</th><th>Needed</th></tr></thead><tbody>'
    + BA.map(([id, n, ch, b, a]) => `<tr><td>${id}</td><td>${n}</td><td>${ch}</td><td class="num">${chip(b)}</td><td class="num">${chip(a)}</td><td class="num">${a.min}</td></tr>`).join('')
    + '</tbody></table></div>';
}
function baMd() {
  return '| ID | Element | Change | Before | After v1.1 | Needed |\n|----|---------|--------|--------|------------|--------|\n'
    + BA.map(([id, n, ch, b, a]) => `| ${id} | ${n} | ${ch} | ${b.ratio.toFixed(2)}:1 ${b.pass ? '' : 'FAIL'} | ${a.ratio.toFixed(2)}:1 ${a.pass ? 'PASS' : 'FAIL'} | ${a.min} |`).join('\n') + '\n';
}

function cmpFrame(theme, label) {
  return `<div><div class="frame anim" data-theme="${theme}" style="padding:16px;display:grid;gap:14px">
    <div class="caption" style="font-weight:700">${label}</div>
    <label class="fld"><span class="label">Email (default)</span><span class="in"><span class="ph">you@example.com</span></span></label>
    <label class="fld"><span class="label">Full name (focused)</span><span class="in focused"><span>Rahul Prajapati</span></span></label>
    <div class="otp"><b class="filled">4</b><b class="filled">8</b><b class="active">&nbsp;</b><b>&nbsp;</b><b>&nbsp;</b><b>&nbsp;</b></div>
    <div style="display:flex;gap:8px;flex-wrap:wrap"><span class="pill accent">${ic('star')}Free</span><span class="pill success">${ic('check')}Verified</span><span class="pill danger">${ic('error')}Over budget</span><span class="pill amber">${ic('info')}Unverified</span></div>
    <div class="bm-card"><div class="t-sec">Utilities</div><div class="caption">Alert at 90% - caption on a card</div><label class="fld" style="margin-top:8px"><span class="in"><span class="ph">placeholder on a field in a card</span></span></label></div>
    <div class="summary"><div class="caption">October 2026 Budget</div><div style="font-size:22px;font-weight:900;color:var(--textPrimary)">₹42,800 <span style="font-size:13px;font-weight:500;color:var(--textTertiary)">/ ₹60,000</span></div></div>
    <nav class="nav" style="margin:0 -16px -16px" aria-label="demo">${['home', 'chart', 'swap', 'groups', 'person'].map((i, k) => `<a href="#" class="${k === 0 ? 'active' : ''}">${ic(i)}<span>${['Home', 'Plans', 'Txns', 'Groups', 'Profile'][k]}</span></a>`).join('')}</nav>
  </div></div>`;
}
module.exports = { baHtml, baMd, cmpFrame, BA };
