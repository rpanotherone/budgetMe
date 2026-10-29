'use strict';
const { ic, nav } = require('./lib');

// One tall "component sheet" frame used by UX-THEME-1 (rendered once per theme).
function sample(theme) {
  return `<div class="frame anim" data-theme="${theme}" role="group" aria-label="Component sheet, ${theme} theme">
  <div class="hdr">
    <div style="display:flex;align-items:center;gap:10px">
      <div style="flex:1"><div class="caption">Good morning,</div><div style="font-size:calc(var(--ts)*18px);font-weight:800;color:var(--textPrimary)">Rahul Prajapati</div></div>
      <div class="chipc"><i>${ic('bell')}</i><span class="dot"></span></div>
      <div class="ring"><span>RP</span></div>
    </div>
    <div class="summary" style="margin-top:18px">
      <div style="display:flex;gap:8px;align-items:flex-start">
        <div style="flex:1"><div class="caption">October 2026 Budget</div>
          <div style="font-size:calc(var(--ts)*24px);font-weight:900;color:var(--textPrimary)">₹42,800 <span style="font-size:13px;font-weight:500;color:var(--textTertiary)">/ ₹60,000</span></div></div>
        <span class="pill amber">${ic('info')}71% used</span>
      </div>
      <div class="prog" style="margin-top:12px" role="progressbar" aria-valuenow="71" aria-valuemin="0" aria-valuemax="100" aria-label="71% of budget used"><i style="width:71%"></i></div>
    </div>
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:12px">
      <div class="bm-card stat" style="padding:10px"><div class="caption">Income</div><div class="v success">₹85,000</div></div>
      <div class="bm-card stat" style="padding:10px"><div class="caption">Expense</div><div class="v danger">₹42,800</div></div>
      <div class="bm-card stat" style="padding:10px"><div class="caption">Savings</div><div class="v accent">₹42,200</div></div>
    </div>
  </div>
  <div style="padding:16px;display:grid;gap:16px">
    <div>
      <div class="sec-label">Top categories</div>
      <div class="bm-card flush">
        <div class="tile"><span class="ic amber">${ic('restaurant')}</span><div class="tx"><div class="tt">Food &amp; Dining</div><div class="st">34% of spend</div></div><b style="color:var(--textPrimary)">₹14,200</b></div>
        <div class="tile"><span class="ic accent">${ic('cart')}</span><div class="tx"><div class="tt">Shopping</div><div class="st">20% of spend</div></div><b style="color:var(--textPrimary)">₹8,500</b></div>
        <div class="tile"><span class="ic success">${ic('bolt')}</span><div class="tx"><div class="tt">Utilities</div><div class="st">Alert at 90%</div></div><b style="color:var(--textPrimary)">₹1,23,456</b></div>
      </div>
    </div>
    <div>
      <div class="sec-label">Buttons</div>
      <div style="display:grid;gap:8px">
        <button class="bm-btn primary">Create account</button>
        <button class="bm-btn primary loading" aria-busy="true">Signing in…</button>
        <button class="bm-btn secondary">Edit</button>
        <button class="bm-btn danger">Sign out ${ic('logout')}</button>
        <button class="bm-btn ghost">Skip for now</button>
        <button class="bm-btn primary disabled" disabled>Continue</button>
        <button class="bm-btn primary focus">Keyboard focus</button>
      </div>
    </div>
    <div>
      <div class="sec-label">Fields</div>
      <div style="display:grid;gap:12px">
        <label class="fld"><span class="label">Email</span><span class="in"><span aria-hidden="true">${ic('person')}</span><span class="ph">you@example.com</span></span></label>
        <label class="fld"><span class="label">Full name (focused)</span><span class="in focused"><span>Rahul Prajapati</span></span></label>
        <label class="fld"><span class="label">Phone (error)</span><span class="in error"><span>98765 4321</span></span><span class="msg">${ic('error')}<span>Enter a valid phone number, for example +919876543210.</span></span></label>
        <label class="fld"><span class="label">Currency (disabled)</span><span class="in disabled"><span>INR</span></span></label>
      </div>
    </div>
    <div>
      <div class="sec-label">OTP boxes</div>
      <div class="otp"><b class="filled">4</b><b class="filled">8</b><b class="active">&nbsp;</b><b>&nbsp;</b><b>&nbsp;</b><b>&nbsp;</b></div>
      <div class="otp" style="margin-top:10px"><b class="err">4</b><b class="err">8</b><b class="err">1</b><b class="err">0</b><b class="err">2</b><b class="err">7</b></div>
    </div>
    <div>
      <div class="sec-label">Pills</div>
      <div style="display:flex;gap:8px;flex-wrap:wrap">
        <span class="pill accent">${ic('star')}Free</span><span class="pill success">${ic('check')}Verified</span><span class="pill amber">${ic('info')}Unverified</span><span class="pill danger">${ic('error')}Over budget</span>
      </div>
    </div>
    <div>
      <div class="sec-label">Offline banner</div>
      <div class="banner" role="status">${ic('cloudoff')}<span style="flex:1">Can't reach the server. Your session is kept — retry when you're back online.</span><button class="retry">Retry</button></div>
    </div>
    <div>
      <div class="sec-label">Step indicator</div>
      <div class="steps"><div class="c on">1</div><div class="l on"></div><div class="c on">2</div><div class="l"></div><div class="c">3</div></div>
      <div style="display:flex;justify-content:space-between;margin-top:8px;font-size:10px;font-weight:600"><span style="color:var(--textTertiary)">Account</span><span style="color:var(--accentText)">Verify</span><span style="color:var(--textTertiary)">Done</span></div>
    </div>
  </div>
  ${nav(0)}
</div>`;
}
module.exports = { sample };
