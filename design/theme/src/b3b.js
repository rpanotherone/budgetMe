'use strict';
// UX-THEME-9 Add expense, UX-THEME-10 Budget plan, UX-THEME-13 Master page (Categories).
const { shell, ic, nav } = require('./lib');
const A = require('./auth');
const B = require('./batch2');
const { CSS: ACSS } = require('./b3a');
const { pair, topnav } = B;

const CSS = ACSS + `
.page { padding: 0 0 20px; }
.hdr2 { display: flex; align-items: center; gap: 4px; padding: 8px 12px 8px 8px; min-height: 56px; }
.hdr2 .t { flex: 1; font-size: calc(var(--ts) * 15px); font-weight: 800; color: var(--textPrimary); }
.hdr2 .iconb { margin: 0; }
.seg { display: flex; margin: 4px 16px 0; padding: 4px; border-radius: var(--r-md); background: var(--field); }
.seg span { flex: 1; min-height: 40px; display: grid; place-items: center; border-radius: var(--r-sm); font-size: calc(var(--ts) * 12px); font-weight: 800; color: var(--textTertiary); text-align: center; }
.seg span.on { background: var(--brand); color: var(--onBrand); }
.amt-card { margin: 12px 16px 0; text-align: center; }
.amt-card .big { font-size: calc(var(--ts) * 36px); font-weight: 900; color: var(--textPrimary); line-height: 1.1; margin-top: 4px; }
.amt-card.err { border-color: var(--danger); }
.cat-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; padding: 0 16px; }
.cat { position: relative; display: grid; justify-items: center; gap: 6px; padding: 12px 6px; min-height: 76px; border-radius: var(--r-md); background: var(--card); border: 1.5px solid var(--border); font-size: calc(var(--ts) * 12px); font-weight: 700; color: var(--textSecondary); text-align: center; box-shadow: 0 2px 12px var(--shadow); }
.cat .ci { width: 34px; height: 34px; }
.cat.sel { border-color: var(--accentText); background: var(--cardHigh); color: var(--textPrimary); }
.cat.sel::after { content: ""; position: absolute; top: 6px; right: 6px; width: 16px; height: 16px; border-radius: 50%; background: var(--accentText); }
.cat .tick { position: absolute; top: 6px; right: 6px; width: 16px; height: 16px; color: var(--background); z-index: 1; } .cat .tick svg { width: 16px; height: 16px; }
.cat.err { border-color: var(--danger); }
.sel-fld { display: block; margin: 0 16px 10px; } .sel-fld .box { display: flex; align-items: center; gap: 10px; min-height: 48px; padding: 0 14px; background: var(--field); border: 1px solid var(--borderStrong); border-radius: var(--r-md); color: var(--textPrimary); font-size: calc(var(--ts) * 14px); }
.sel-fld .box svg { width: 18px; height: 18px; color: var(--textTertiary); flex: none; } .sel-fld .box .v { flex: 1; } .sel-fld .box .ph { color: var(--textTertiary); flex: 1; } .sel-fld .box .dn { width: 22px; height: 22px; }
.sel-fld.focus .box { border-color: var(--brand); border-width: 1.2px; } .sel-fld.err .box { border-color: var(--danger); }
.sel-fld .label { display: block; margin-bottom: 6px; } .sel-fld .msg { display: flex; gap: 6px; margin-top: 6px; color: var(--dangerText); font-size: calc(var(--ts) * 12px); } .sel-fld .msg svg { width: 14px; height: 14px; flex: none; margin-top: 1px; }
.two { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; margin: 0 16px 10px; }
.tgl { display: flex; align-items: center; justify-content: center; gap: 8px; min-height: 48px; border-radius: var(--r-md); border: 1px solid var(--borderStrong); color: var(--textSecondary); font-size: calc(var(--ts) * 13px); font-weight: 700; background: transparent; }
.tgl svg { width: 18px; height: 18px; } .tgl.on { border: 1.5px solid var(--accentText); background: var(--cardHigh); color: var(--textPrimary); }
.drop { margin: 0 16px 10px; display: grid; justify-items: center; gap: 4px; padding: 18px 12px; border: 1.5px dashed var(--borderStrong); border-radius: var(--r-md); color: var(--textSecondary); font-size: calc(var(--ts) * 13px); text-align: center; } .drop svg { width: 28px; height: 28px; color: var(--textTertiary); }
.attach { margin: 0 16px 10px; display: flex; align-items: center; gap: 12px; padding: 10px 12px; min-height: 64px; border: 1px solid var(--border); border-radius: var(--r-md); background: var(--card); }
.attach .th { width: 44px; height: 44px; border-radius: var(--r-xs); background: var(--cardHigh); border: 1px solid var(--border); display: grid; place-items: center; color: var(--textSecondary); flex: none; } .attach .th svg { width: 22px; height: 22px; }
.freq { display: flex; flex-wrap: wrap; gap: 8px; margin: 0 16px 10px; }
.warnb { display: flex; gap: 10px; margin: 4px 16px 0; padding: 12px; border-radius: var(--r-md); background: color-mix(in srgb, var(--danger) 12%, transparent); border: 1px solid color-mix(in srgb, var(--danger) 35%, transparent); color: var(--dangerText); font-size: calc(var(--ts) * 13px); line-height: 1.35; font-weight: 700; } .warnb svg { width: 20px; height: 20px; flex: none; }
.bs { position: absolute; left: 0; right: 0; bottom: 0; z-index: 3; background: var(--surfaceHigh); border-top: 1px solid var(--border); border-radius: var(--r-xl) var(--r-xl) 0 0; box-shadow: 0 -8px 24px var(--shadow); padding: 8px 20px 24px; max-height: 92%; overflow: hidden; }
.bs .grab { width: 36px; height: 4px; border-radius: 2px; background: var(--textTertiary); opacity: .55; margin: 0 auto 4px; }
.bs h3 { margin: 0; font-size: calc(var(--ts) * 18px); font-weight: 800; color: var(--textPrimary); } .bs .hd { display: flex; align-items: center; min-height: 48px; }
.row { display: flex; align-items: center; gap: 12px; min-height: 56px; padding: 8px 12px; border: 1.5px solid var(--border); border-radius: var(--r-md); margin-bottom: 8px; color: var(--textPrimary); }
.row.sel { background: var(--cardHigh); border-color: var(--accentText); } .row .tx { flex: 1; } .row .tx b { display: block; font-size: calc(var(--ts) * 14px); font-weight: 700; } .row .tx span { font-size: calc(var(--ts) * 12px); color: var(--textSecondary); }
.row .rd { width: 24px; height: 24px; border-radius: 50%; border: 2px solid var(--textTertiary); display: grid; place-items: center; flex: none; } .row.sel .rd { background: var(--accentText); border-color: var(--accentText); } .row .rd svg { width: 16px; height: 16px; color: var(--background); }
.cal { display: grid; grid-template-columns: repeat(7, 1fr); gap: 2px; text-align: center; margin-top: 8px; } .cal .w { font-size: calc(var(--ts) * 12px); color: var(--textTertiary); min-height: 32px; display: grid; place-items: center; }
.cal .d { min-height: 40px; display: grid; place-items: center; border-radius: 50%; font-size: calc(var(--ts) * 13px); color: var(--textPrimary); border: 1px solid transparent; } .cal .d.mu { color: var(--textTertiary); } .cal .d.today { border-color: var(--accentText); } .cal .d.on { background: var(--brand); color: var(--onBrand); font-weight: 800; border-color: transparent; }
.dlg2 { position: absolute; z-index: 3; left: 24px; right: 24px; top: 50%; transform: translateY(-50%); background: var(--surfaceHigh); border-radius: var(--r-xl); padding: 24px; box-shadow: 0 12px 32px var(--shadow); }
.dlg2 h2 { margin: 0 0 12px; font-size: calc(var(--ts) * 22px); font-weight: 400; } .dlg2 p { margin: 0; color: var(--textSecondary); font-size: calc(var(--ts) * 14px); line-height: 1.5; }
.tb.danger { color: var(--dangerText); }
.pstage { position: relative; overflow: hidden; }
.pstage .scrim { position: absolute; inset: 0; background: var(--scrim); z-index: 2; }
/* budget plan */
.env { margin: 12px 16px 0; display: flex; align-items: center; gap: 12px; }
.unal { display: flex; justify-content: space-between; align-items: center; margin: 10px 16px 0; padding: 12px 14px; border-radius: var(--r-md); background: var(--card); border: 1px solid var(--border); }
.alloc { display: flex; align-items: center; gap: 12px; padding: 11px 12px; min-height: 64px; border-bottom: 1px solid var(--border); } .alloc:last-child { border-bottom: 0; }
.addc { margin: 12px 16px 0; display: flex; align-items: center; justify-content: center; gap: 8px; min-height: 48px; border: 1.5px dashed var(--borderStrong); border-radius: var(--r-md); color: var(--accentText); font-weight: 700; font-size: calc(var(--ts) * 13px); } .addc svg { width: 18px; height: 18px; }
.note { display: flex; gap: 10px; margin: 12px 16px 0; padding: 12px; border-radius: var(--r-md); background: color-mix(in srgb, var(--amber) 12%, transparent); border: 1px solid color-mix(in srgb, var(--amber) 25%, transparent); font-size: calc(var(--ts) * 12px); line-height: 1.45; color: var(--textSecondary); } .note svg { width: 18px; height: 18px; color: var(--amberText); flex: none; }
.pbar { height: 8px; border-radius: 99px; background: var(--field); position: relative; } .pbar i { display: block; height: 100%; border-radius: 99px; } .pbar u { position: absolute; top: -3px; bottom: -3px; width: 2px; background: var(--textSecondary); border-radius: 1px; }
.pbar i.warn { background: var(--amber); } .pbar i.ok { background: var(--success); } .pbar i.over { background: var(--danger); }
/* master */
.mh { display: flex; align-items: center; gap: 4px; padding: 8px 8px 8px 4px; min-height: 64px; background: var(--surface); border-bottom: 1px solid var(--border); }
.mh .tt { flex: 1; } .mh .tt .caption { display: block; } .mh .tt b { font-size: calc(var(--ts) * 18px); font-weight: 900; color: var(--textPrimary); }
.mh .iconb { margin: 0; }
.msec { padding: 14px 16px 8px; color: var(--textTertiary); font-size: calc(var(--ts) * 11px); font-weight: 900; text-transform: uppercase; }
.mrow { display: flex; align-items: center; gap: 12px; padding: 11px 12px; min-height: 60px; border-bottom: 1px solid var(--border); } .mrow:last-child { border-bottom: 0; } .mrow.child { padding-left: 36px; }
.mrow .ci { width: 38px; height: 38px; } .mrow .tx b { display: block; font-size: calc(var(--ts) * 13px); font-weight: 900; color: var(--textPrimary); } .mrow .tx { flex: 1; min-width: 0; }
.mrow.hover { background: var(--cardHigh); } .mrow.pressed { background: color-mix(in srgb, var(--accent) 16%, var(--cardHigh)); }
.sw8 { display: flex; flex-wrap: wrap; gap: 4px; margin: 0 16px 10px; } .sw8 span { width: 48px; height: 48px; display: grid; place-items: center; } .sw8 i { width: 32px; height: 32px; border-radius: 50%; display: grid; place-items: center; border: 2px solid transparent; } .sw8 i.on { box-shadow: 0 0 0 2px var(--surface), 0 0 0 4px var(--accentText); } .sw8 svg { width: 18px; height: 18px; color: #fff; }
`;

// ---------- UX-9 Add expense ----------
const GM = { danger: 'gDanger', success: 'gSuccess', accentText: 'gAccent', chartBlue: 'gBlue', amber: 'gAmber' };
const cat = (i, role, label, sel, err) => `<div class="cat ${sel ? 'sel' : ''} ${err ? 'err' : ''}" role="radio" aria-checked="${!!sel}" aria-label="${label}">${sel ? `<span class="tick">${ic('check')}</span>` : ''}<span class="ci" style="--c:var(--${role});--g:var(--${GM[role]})">${ic(i)}</span>${label}</div>`;
const sf = (label, icon, val, o = {}) => `<div class="sel-fld ${o.cls || ''}"><span class="label">${label}</span><span class="box">${ic(icon)}${val ? `<span class="v">${val}</span>` : `<span class="ph">${o.ph || ''}</span>`}${o.nochev ? '' : `<span class="dn">${ic('down')}</span>`}</span>${o.msg ? `<span class="msg" role="alert">${ic('error')}<span>${o.msg}</span></span>` : ''}</div>`;

function form(theme, o = {}) {
  const { ts = 1, errors = false, saving = false, recurring = false, receipt = 'none', overlay = '', amount = '₹680', h = 0 } = o;
  const catErr = errors;
  return `<div class="frame pstage anim" data-theme="${theme}" style="--ts:${ts};${h ? `height:${h}px;` : ''}display:flex;flex-direction:column"><div class="page" style="flex:1;overflow:hidden">
  <div class="hdr2"><button class="iconb" aria-label="Close">${ic('close')}</button><span class="t">Add Expense</span><span class="pill accent">October 2026</span></div>
  <div class="seg" role="tablist"><span>Income</span><span class="on" role="tab" aria-selected="true">Expense</span></div>
  <div class="bm-card amt-card ${errors ? 'err' : ''}"><div class="caption">Amount</div><div class="big">${errors ? '<span style="color:var(--textTertiary)">₹0</span>' : amount}</div><div class="${errors ? '' : 'caption'}" style="${errors ? 'color:var(--dangerText);font-size:calc(var(--ts)*12px);display:flex;gap:6px;justify-content:center;margin-top:4px' : ''}" ${errors ? 'role="alert"' : ''}>${errors ? ic('error').replace('<svg', '<svg style="width:14px;height:14px"') + 'Enter an amount greater than ₹0.' : 'Tap to edit'}</div></div>
  <div class="t-sec" style="margin:16px 16px 8px">Category</div>
  <div class="cat-grid" role="radiogroup" aria-label="Category">${cat('restaurant', 'danger', 'Dining', !catErr, catErr)}${cat('cart', 'success', 'Grocery', false, catErr)}${cat('car', 'accentText', 'Transport', false, catErr)}${cat('bulb', 'chartBlue', 'Utilities', false, catErr)}${cat('more', 'accentText', 'More', false, catErr).replace('--c:var(--accentText)', '--c:var(--textTertiary)').replace('--g:var(--gAccent)', '--g:var(--textSecondary)')}</div>
  ${catErr ? `<div class="msg" style="margin:6px 16px 0;display:flex;gap:6px;color:var(--dangerText);font-size:calc(var(--ts)*12px)" role="alert">${ic('error').replace('<svg', '<svg style="width:14px;height:14px;flex:none"')}<span>Choose a category.</span></div>` : ''}
  <div style="height:16px"></div>
  ${sf('Description', 'edit', errors ? '' : 'Pizza Palace', { ph: 'What was it for?', nochev: true, cls: errors ? 'err' : 'focus', msg: errors ? 'Add a short description.' : '' })}
  ${sf('Date', 'calendar', 'Today, 29 Oct 2026')}
  ${sf('Budget plan', 'chart', 'October 2026 | Monthly')}
  ${receipt === 'attached' ? `<div class="attach"><span class="th">${ic('camera')}</span><div class="cm"><div class="cn">receipt_pizza_palace.jpg</div><div class="caption">1.2 MB</div></div><button class="iconb" aria-label="Remove receipt" style="margin:0">${ic('trash')}</button></div>` : receipt === 'error' ? `<div class="drop" style="border-color:var(--danger)">${ic('upload')}<span>Add receipt (photo or PDF)</span></div><div class="msg" style="margin:-4px 16px 10px;display:flex;gap:6px;color:var(--dangerText);font-size:calc(var(--ts)*12px)" role="alert">${ic('error').replace('<svg', '<svg style="width:14px;height:14px;flex:none"')}<span>That file is larger than 10 MB. Choose a smaller photo or PDF.</span></div>` : ''}
  <div class="two"><button class="tgl ${receipt === 'attached' ? 'on' : ''}">${ic('camera')}Receipt${receipt === 'attached' ? ' attached' : ''}</button><button class="tgl ${recurring ? 'on' : ''}">${ic('refresh')}Recurring${recurring ? ': Monthly' : ''}</button></div>
  ${receipt === 'none' && !recurring && !errors ? '' : ''}
  ${recurring ? `<div class="freq" role="radiogroup" aria-label="Repeat"><span class="chip neutral">Daily</span><span class="chip neutral">Weekly</span><span class="chip accent sel" aria-checked="true">${ic('check')}Monthly</span><span class="chip neutral">Yearly</span></div>${sf('Ends', 'calendar', 'Never')}` : ''}
  ${receipt === 'none' && !errors ? `<div class="drop">${ic('upload')}<span>Add receipt (photo or PDF)</span><span class="caption">Placeholder: capture and upload arrive with the receipts module</span></div>` : ''}
  <div class="warnb" role="status">${ic('warning')}<span>After this expense, Dining will reach 98% of its ₹10,000 budget.</span></div>
  <div style="margin:16px 16px 0">${saving ? '<button class="bm-btn busy loading" aria-busy="true">Saving...</button>' : '<button class="bm-btn primary">Save Expense</button>'}</div>
  </div>${overlay}</div>`;
}
const scrim = '<div class="scrim"></div>';
const sheetCat = `${scrim}<div class="bs" role="dialog" aria-modal="true" aria-label="Category"><div class="grab"></div><div class="hd"><h3>Category</h3></div>
  <div class="srch" style="margin:0 0 12px">${ic('search')}<span>Search categories</span></div>
  <div class="row sel"><span class="ci" style="--c:var(--danger);--g:var(--gDanger)">${ic('restaurant')}</span><span class="tx"><b>Dining</b><span>Food &amp; dining</span></span><span class="rd">${ic('check')}</span></div>
  <div class="row"><span class="ci" style="--c:var(--success);--g:var(--gSuccess)">${ic('cart')}</span><span class="tx"><b>Grocery</b><span>Food &amp; dining</span></span><span class="rd"></span></div>
  <div class="row"><span class="ci" style="--c:var(--accentText);--g:var(--gAccent)">${ic('car')}</span><span class="tx"><b>Transport</b><span>Travel</span></span><span class="rd"></span></div>
  <div class="addc" style="margin:0">${ic('add')}Add category</div></div>`;
const days = (() => { let s = ''; ['M', 'T', 'W', 'T', 'F', 'S', 'S'].forEach((d) => { s += `<span class="w">${d}</span>`; }); s += '<span></span><span></span><span></span>'; for (let d = 1; d <= 31; d++) s += `<span class="d ${d === 29 ? 'on' : ''}">${d}</span>`; return s; })();
const sheetDate = `${scrim}<div class="bs" role="dialog" aria-modal="true" aria-label="Select date"><div class="grab"></div><div class="caption" style="margin-top:4px">Select date</div><div class="hd"><h3 style="flex:1">Thu, 29 Oct</h3><button class="iconb" aria-label="Previous month" style="margin:0"><span style="transform:rotate(180deg);display:grid">${ic('chev')}</span></button><span class="t-sec" style="margin:0 4px">October 2026</span><button class="iconb" aria-label="Next month" style="margin:0">${ic('chev')}</button></div>
  <div class="cal" role="grid">${days}</div><div class="acts" style="display:flex;justify-content:flex-end;gap:8px;margin-top:8px"><button class="tb cancel">Cancel</button><button class="tb">OK</button></div></div>`;
const sheetPlan = `${scrim}<div class="bs" role="dialog" aria-modal="true" aria-label="Budget plan"><div class="grab"></div><div class="hd"><h3>Budget plan</h3></div>
  <div class="row sel"><span class="tx"><b>October 2026</b><span>Monthly | ₹60,000</span></span><span class="rd">${ic('check')}</span></div>
  <div class="row"><span class="tx"><b>Q4 2026</b><span>Quarterly | ₹1,80,000</span></span><span class="rd"></span></div>
  <div class="row"><span class="tx"><b>Goa trip</b><span>One-time | ₹45,000</span></span><span class="rd"></span></div>
  <div class="addc" style="margin:0">${ic('add')}Create plan</div></div>`;
const dlgUnsaved = `${scrim}<div class="dlg2" role="alertdialog" aria-modal="true" aria-label="Discard changes?"><h2>Discard changes?</h2><p>You have unsaved changes. If you leave now, this expense will not be saved.</p><div style="display:flex;justify-content:flex-end;gap:8px;margin-top:16px"><button class="tb">Keep editing</button><button class="tb danger">Discard</button></div></div>`;

function build9() {
  const F = (o, cap) => pair((t) => form(t, { h: 1060, ...o }), cap);
  const O = (ov, cap, o = {}) => pair((t) => form(t, { h: 760, overlay: ov, ...o }), cap);
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-8-transactions.html">UX-THEME-8</a> <a href="ux-theme-10-budget-plan.html">UX-THEME-10</a> <a href="notes-ux-theme-9.md">notes</a>')}
  <h1>UX-THEME-9: Add expense <span class="badge">v1 - In review</span></h1>
  <p class="lead">Matches the existing Phase 2 form (close, title, month pill, Income/Expense switch, amount card, category grid, Description / Date / Budget plan fields, Receipt and Recurring, over-budget warning, Save Expense) and adds the states it lacks: validation, pickers, recurring, receipt, saving, unsaved-changes dialog. Non-tab screen: top-left Close (X, 48 dp, "Close"), no bottom nav (FE-042). Roles only (plus the proposed <code>chartBlue</code> for the Utilities category). Dark frames show today's dark values. Text scale: the form is a scroll view, fields stack, the Receipt / Recurring pair becomes one column at 1.5x and above (FE-045).</p>
  <h2>1. Default (filled, over-budget warning)</h2>${F({}, 'default')}
  <h2>2. Validation errors (Save tapped with an empty form)</h2><p>Amount card gets a <code>danger</code> border and a message; unselected category tiles get a <code>danger</code> border and "Choose a category."; Description gets the field error. Messages are <code>role=alert</code>; focus moves to the first invalid control; the error is also stated in text, not colour alone.</p>${F({ errors: true }, 'errors')}
  <h2>3. Recurring, receipt attached, receipt too large</h2>${F({ recurring: true, receipt: 'attached' }, 'recurring Monthly + receipt attached')}${F({ receipt: 'error' }, 'receipt over 10 MB')}
  <h2>4. Saving</h2><p>Primary becomes the busy button "Saving..."; the form stays readable but is not editable (inputs <code>aria-disabled</code>); success returns to the previous screen with a SnackBar "Expense saved" (inverse style).</p>${F({ saving: true }, 'saving')}
  <h2>5. Pickers</h2>${O(sheetCat, 'Category picker (sheet)')}${O(sheetDate, 'Date picker (sheet; the platform picker is acceptable on Android/iOS with these colours)')}${O(sheetPlan, 'Budget plan picker (sheet)')}
  <h2>6. Unsaved-changes dialog</h2><p>Shown on Close / system Back when any field changed. Keep editing = <code>accentText</code>, Discard = <code>dangerText</code> 700 (both 48 high). Esc and the barrier mean "Keep editing".</p>${O(dlgUnsaved, 'Discard changes?')}
  <h2>7. Large text (1.3)</h2>${F({ ts: 1.3 }, 'text scale 1.3')}
  <h2>8. Redlines and roles</h2><div class="scroll"><table class="t"><tbody>
  <tr><td>Header</td><td>Close 48 x 48 (icon 24 <code>textPrimary</code>), title 15/800, month pill (accent)</td></tr>
  <tr><td>Type switch</td><td>track <code>field</code> (today black 22 %), selected segment <code>brand</code> + <code>onBrand</code>, unselected <code>textTertiary</code> 12/800; segment 40 px in a 4 px padded track (48 target incl. padding)</td></tr>
  <tr><td>Amount card</td><td><code>BmCard</code>: caption "Amount" 12 <code>textTertiary</code>, value 36/900 <code>textPrimary</code>, "Tap to edit" caption; editing = text input with caret in <code>brand</code> and a ₹ prefix; error border <code>danger</code></td></tr>
  <tr><td>Category tiles</td><td>3 per row, min 76 px, <code>card</code> + 1.5 px <code>border</code>; glyph tile 34 (tint 18 %, glyph: dark graphic role, light *Text role, Utilities uses <code>chartBlue</code>); selected = 1.5 px <code>accentText</code> border + <code>cardHigh</code> fill + check badge (shape, not colour alone); semantics radio group "Category"</td></tr>
  <tr><td>Select fields</td><td>label 12 <code>textSecondary</code>, box 48 high, <code>field</code> + 1 px <code>borderStrong</code>, leading icon 18 <code>textTertiary</code>, value 14 <code>textPrimary</code>, chevron down; focus <code>brand</code> 1.2 px (dark v1.1 <code>focusRing</code>); error <code>danger</code> + message</td></tr>
  <tr><td>Receipt / Recurring</td><td>two 48 px toggle buttons (secondary style); on = 1.5 px <code>accentText</code> border + <code>cardHigh</code> + label change ("Receipt attached", "Recurring: Monthly"); recurring reveals frequency chips (Daily, Weekly, Monthly, Yearly; radio group; selected = ring + check) and an "Ends" field</td></tr>
  <tr><td>Receipt placeholder</td><td>dashed 1.5 px <code>borderStrong</code> drop area, upload icon 28 <code>textTertiary</code>, text 13 <code>textSecondary</code>; attached = 64 px row with thumbnail, name, size and a 48 px remove button (trash, "Remove receipt"); error text under it. Upload itself is a later module</td></tr>
  <tr><td>Warning</td><td>as today: <code>danger</code> 12 % fill, 35 % border, warning icon + 13/700 <code>dangerText</code> (live status)</td></tr>
  <tr><td>Pickers</td><td>sheet spec of UX-THEME-2 (<code>surfaceHigh</code>, radius 18, handle, scrim); rows 56 px with radio + check; calendar days 40 px, selected <code>brand</code> + <code>onBrand</code>, today = 1 px <code>accentText</code> ring, out-of-month <code>textTertiary</code></td></tr>
  <tr><td>Dialog</td><td>UX-THEME-12 dialog spec: <code>surfaceHigh</code>, radius 18, title 22 regular, body 14 <code>textSecondary</code></td></tr></tbody></table></div></div>`;
  return shell({ title: 'BudgetMe Add Expense', body, extraCss: CSS });
}

// ---------- UX-10 Budget plan ----------
const alloc = (i, role, name, alert, amt, extra = '') => `<div class="alloc"><span class="ci" style="--c:var(--${role});--g:var(--${GM[role]})">${ic(i)}</span><div class="cm"><div class="cn">${name}</div><div class="caption">${alert}</div>${extra}</div><span class="pill ${role === 'danger' ? 'danger' : role === 'success' ? 'success' : role === 'chartBlue' ? 'accent' : 'accent'}" style="background:color-mix(in srgb,var(--${role}) 18%, transparent);color:var(--${role === 'accentText' ? 'accentText' : role === 'danger' ? 'dangerText' : role === 'success' ? 'successText' : 'chartBlue'})">₹${amt}</span></div>`;
function plan(theme, o = {}) {
  const { step = 1, state = 'ok', ts = 1, h = 0, sheet = false } = o;
  const over = state === 'over'; const done = state === 'done';
  const unal = over ? ['-₹3,500', 'dangerText', 'Over-allocated by ₹3,500'] : done ? ['₹0', 'successText', 'Everything is allocated'] : ['₹21,500', 'amberText', 'Unallocated'];
  let body;
  if (step === 2) {
    const pr = (n, name, spent, of, pct, cls, alertAt, status) => `<div class="alloc"><div class="cm" style="flex:1"><div style="display:flex;justify-content:space-between;gap:8px"><span class="cn">${name}</span><span class="cn" style="font-weight:800;color:var(--${cls === 'over' ? 'dangerText' : 'textPrimary'})">${spent} <span style="font-weight:500;color:var(--textTertiary)">/ ${of}</span></span></div><div class="pbar" style="margin:8px 0 6px" role="progressbar" aria-valuenow="${pct}" aria-valuemin="0" aria-valuemax="100" aria-label="${name} ${pct}% used${cls === 'over' ? ', over budget' : ''}"><i class="${cls}" style="width:${Math.min(pct, 100)}%"></i><u style="left:${alertAt}%" title="Alert threshold"></u></div><div class="caption" style="${cls === 'over' ? 'color:var(--dangerText);font-weight:800' : ''}">${status}</div></div></div>`;
    body = `<div class="t-sec" style="margin:16px 16px 8px">Review</div><div class="bm-card flush" style="margin:0 16px">${pr(1, 'Dining', '₹9,200', '₹10,000', 92, 'warn', 80, '92% used | alert at 80% reached')}${pr(2, 'Groceries', '₹6,500', '₹10,000', 65, 'ok', 80, '65% used')}${pr(3, 'Transport', '₹8,900', '₹8,500', 105, 'over', 75, 'Over by ₹400')}${pr(4, 'Utilities', '₹4,000', '₹10,000', 40, 'ok', 90, '40% used')}</div>
    <div class="caption" style="margin:8px 16px 0">The vertical tick on each bar marks the alert threshold.</div><div style="margin:16px 16px 0"><button class="bm-btn primary">Save Plan</button></div><div style="margin:8px 16px 0"><button class="bm-btn ghost">Back to allocation</button></div>`;
  } else if (state === 'empty') {
    body = `<div class="stateblk">${ic('pie')}<div class="t-sec">No categories yet</div><div class="caption">Add categories to split your ₹60,000 envelope.</div><button class="bm-btn primary inline" style="margin-top:12px">Add category</button></div>`;
  } else {
    body = `<div class="t-sec" style="margin:16px 16px 8px">Category allocations</div><div class="bm-card flush" style="margin:0 16px">${alloc('restaurant', 'danger', 'Dining', 'Alert at 80%', '10,000')}${alloc('cart', 'success', 'Groceries', 'Alert at 80%', '10,000')}${alloc('car', 'accentText', 'Transport', 'Alert at 75%', '8,500')}${alloc('bulb', 'chartBlue', 'Utilities', 'Alert at 90%', over ? '13,500' : '10,000')}</div>
    <div class="addc">${ic('add')}Add category</div><div class="note">${ic('info')}<span>Alert threshold triggers a notification when spending reaches that percent of your allocation.</span></div>
    ${over ? `<div style="margin:12px 16px 0">${A.errBanner('Allocations exceed the total envelope by ₹3,500. Reduce a category to continue.')}</div>` : ''}
    <div style="margin:16px 16px 0">${over ? '<button class="bm-btn locked" aria-disabled="true">Continue to Review</button>' : '<button class="bm-btn primary">Continue to Review</button>'}</div>`;
  }
  const summaryCard = `<div class="bm-card env"><div style="flex:1"><div class="t-sec">October 2026 | Monthly Budget</div><div class="caption">Total envelope: ₹60,000</div></div><button class="iconb" aria-label="Edit envelope" style="margin:-6px -8px;color:var(--accentText)">${ic('edit')}</button></div>
  <div class="unal"><span class="body">${unal[2]}</span><b style="color:var(--${unal[1]});font-size:calc(var(--ts)*16px);font-weight:900">${unal[0]}</b></div>`;
  const sh = sheet ? `<div class="scrim"></div><div class="bs" role="dialog" aria-modal="true" aria-label="Dining allocation"><div class="grab"></div><div class="hd"><h3 style="flex:1">Dining allocation</h3><button class="iconb" aria-label="Close" style="margin:0">${ic('close')}</button></div>
    ${A.field({ label: 'Amount', ph: '', value: '₹10,000', icon: 'rupee', state: 'focused' })}<div class="label" style="margin:14px 0 8px">Alert at</div><div class="freq" style="margin:0 0 14px" role="radiogroup" aria-label="Alert threshold"><span class="chip neutral">50%</span><span class="chip neutral">75%</span><span class="chip accent sel" aria-checked="true">${ic('check')}80%</span><span class="chip neutral">90%</span></div><button class="bm-btn primary">Save</button></div>` : '';
  return `<div class="frame pstage anim" data-theme="${theme}" style="--ts:${ts};${h ? `height:${h}px;` : ''}display:flex;flex-direction:column"><div class="page" style="flex:1;overflow:hidden">
  <div class="hdr2"><button class="iconb" aria-label="Back">${ic('back')}</button><span class="t">Budget Plan</span><span class="pill accent">Monthly</span></div>
  <div style="padding:8px 16px 0">${(function () { const L = ['Details', 'Allocate', 'Review']; const cur = step; return `<div class="steps">${L.map((_, i) => `<div class="c ${i <= cur ? 'on' : ''}">${i + 1}</div>${i < 2 ? `<div class="l ${i < cur ? 'on' : ''}"></div>` : ''}`).join('')}</div><div style="display:flex;justify-content:space-between;margin:8px 0 4px;font-size:calc(var(--ts)*10px);font-weight:600">${L.map((l, i) => `<span style="color:var(--${i === cur ? 'accentText' : 'textTertiary'})">${l}</span>`).join('')}</div>`; })()}</div>
  ${summaryCard}${body}</div>${sh}</div>`;
}
function build10() {
  const P = (o, cap, h = 900) => pair((t) => plan(t, { h, ...o }), cap);
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-9-add-expense.html">UX-THEME-9</a> <a href="ux-theme-13-master-categories.html">UX-THEME-13</a> <a href="notes-ux-theme-10.md">notes</a>')}
  <h1>UX-THEME-10: Budget plan <span class="badge">v1 - In review</span></h1>
  <p class="lead">Three-step wizard (Details, Allocate, Review) with <code>BmStepIndicator</code>. Matches the existing Allocate page (envelope card, Unallocated, allocation rows with alert threshold, Add category, info note, Continue to Review) and adds over-allocated, fully allocated, empty, allocation editor and the Review step with progress bars and the over-budget state. Non-tab screen: top-left Back (48 dp). Roles only (+ proposed <code>chartBlue</code>). Text scale: rows wrap, the page scrolls, amount pills move under the name at 1.5x and above (FE-045).</p>
  <h2>1. Allocate: default (unallocated ₹21,500)</h2>${P({ step: 1 }, 'default')}
  <h2>2. Allocate: over-allocated, all allocated, empty</h2><p>Unallocated amount colour follows state, and its label changes too: "Over-allocated by ₹3,500" (<code>dangerText</code>, with an error banner and Continue disabled as the locked button), "Everything is allocated" (<code>successText</code>), default "Unallocated" (<code>amberText</code>).</p>
  ${P({ step: 1, state: 'over' }, 'over-allocated')}${P({ step: 1, state: 'done' }, 'fully allocated')}${P({ step: 1, state: 'empty' }, 'empty', 700)}
  <h2>3. Allocation editor (sheet)</h2>${P({ step: 1, sheet: true }, 'edit Dining', 760)}
  <h2>4. Review: progress bars and over-budget</h2><p>Bars are 8 px on <code>field</code>; fill colour by state: <code>success</code> under the alert threshold, <code>amber</code> at or past the threshold, <code>danger</code> over 100 %. The state is also written in text ("92% used | alert at 80% reached", "Over by ₹400") and the bar has <code>role=progressbar</code>. A 2 px tick (<code>textSecondary</code>) marks the alert threshold.</p>${P({ step: 2 }, 'review')}
  <h2>5. Large text (1.3)</h2>${P({ step: 1, ts: 1.3 }, 'text scale 1.3', 1000)}
  <h2>6. Redlines and roles</h2><div class="scroll"><table class="t"><tbody>
  <tr><td>Header</td><td>Back 48 x 48, title 15/800, "Monthly" accent pill</td></tr>
  <tr><td>Steps</td><td><code>BmStepIndicator</code> as UX-THEME-6</td></tr>
  <tr><td>Envelope card</td><td><code>BmCard</code>: "October 2026 | Monthly Budget" 13/700 <code>textPrimary</code>, "Total envelope: ₹60,000" caption; edit icon button 48 x 48, icon <code>accentText</code>, "Edit envelope"</td></tr>
  <tr><td>Unallocated</td><td>row on <code>card</code> + <code>border</code>: label 14 <code>textSecondary</code>, amount 16/900 in the *Text role of the state</td></tr>
  <tr><td>Allocation row</td><td>min height 64; tile 34 (glyph per tone rule), name 13/700, "Alert at 80%" caption, amount pill (tone tint, *Text label); tapping opens the editor sheet</td></tr>
  <tr><td>Add category</td><td>dashed 1.5 px <code>borderStrong</code> box, 48 high, label + icon <code>accentText</code> 13/700 (today brand, 2.7:1 on dark raised surfaces)</td></tr>
  <tr><td>Info note</td><td>amber 12 % fill, 25 % border, icon <code>amberText</code>, text 12 <code>textSecondary</code></td></tr>
  <tr><td>Editor sheet</td><td>UX-THEME-2 sheet; amount field with ₹ prefix; threshold chips 50/75/80/90 (radio group, selected = ring + check); primary Save</td></tr></tbody></table></div></div>`;
  return shell({ title: 'BudgetMe Budget Plan', body, extraCss: CSS });
}

// ---------- UX-13 Master page (Categories) ----------
const mrow = (i, role, title, sub, trail, o = {}) => `<div class="mrow ${o.child ? 'child' : ''} ${o.state || ''}"><span class="ci" style="--c:var(--${role});--g:var(--${GM[role]})">${ic(i)}</span><div class="tx"><b>${title}</b><span class="caption">${sub}</span></div>${trail}</div>`;
const chevT = `<span style="width:24px;height:24px;color:var(--textTertiary)">${ic('chev')}</span>`;
const amtPill = (role, t) => `<span class="pill" style="background:color-mix(in srgb,var(--${role}) 18%, transparent);color:var(--${role === 'accentText' ? 'accentText' : role === 'danger' ? 'dangerText' : 'successText'})">${t}</span>`;
function master(theme, o = {}) {
  const { state = 'list', seg = 0, ts = 1, h = 0 } = o;
  const tabs = ['All', 'Expense', 'Income', 'Custom'];
  let content;
  if (state === 'empty') content = `<div class="stateblk">${ic('tree')}<div class="t-sec">No custom categories</div><div class="caption">Create one to track spending your way.</div><button class="bm-btn primary inline" style="margin-top:12px">Add category</button></div>`;
  else if (state === 'form') {
    content = `<div class="msec">Add category</div><div style="padding:0 16px 8px">${A.field({ label: 'Category name', ph: 'Category name...', value: state === 'form' && o.err ? '' : 'Eating out', icon: 'edit', state: o.err ? 'error' : 'focused', msg: o.err ? 'Enter a category name.' : '' })}</div>
      <div class="two" style="margin-top:6px"><div class="sel-fld" style="margin:0"><span class="label">Colour</span><span class="box"><span style="width:18px;height:18px;border-radius:50%;background:var(--danger);flex:none"></span><span class="v">Red</span><span class="dn">${ic('down')}</span></span></div><div class="sel-fld" style="margin:0"><span class="label">Icon</span><span class="box">${ic('restaurant')}<span class="v">Restaurant</span><span class="dn">${ic('down')}</span></span></div></div>
      <div class="label" style="margin:4px 16px 4px">Colour</div><div class="sw8" role="radiogroup" aria-label="Colour">${[['danger', 1], ['amber', 0], ['success', 0], ['accentText', 0], ['chartBlue', 0], ['brand', 0]].map(([r, on]) => `<span><i class="${on ? 'on' : ''}" style="background:var(--${r})">${on ? ic('check') : ''}</i></span>`).join('')}</div>
      ${sf('Parent category', 'tree', 'Food & dining')}<div style="margin:12px 16px 0"><button class="bm-btn primary">Save Category</button></div>`;
  } else {
    content = `<div class="msec">Food &amp; dining</div><div class="bm-card flush" style="margin:0 16px">${mrow('restaurant', 'danger', 'Dining Out', '12 transactions | October', chevT)}${mrow('restaurant', 'danger', 'Restaurants', '8 txns', amtPill('danger', '₹7,200'), { child: true })}${mrow('restaurant', 'danger', 'Food Delivery', '4 txns', amtPill('danger', '₹2,000'), { child: true, state: 'hover' })}</div>
      <div class="msec">Transport</div><div class="bm-card flush" style="margin:0 16px">${mrow('car', 'accentText', 'Transport', '6 transactions', chevT)}${mrow('gas', 'accentText', 'Fuel', 'Monthly fuel spend', amtPill('accentText', '₹4,800'), { child: true })}</div>
      <div class="msec">Income</div><div class="bm-card flush" style="margin:0 16px">${mrow('work', 'success', 'Salary', '1 transaction | Oct 1', amtPill('success', '₹85,000'))}</div>
      <div style="margin:16px 16px 0"><button class="bm-btn secondary">${ic('add')}Add category</button></div>`;
  }
  return `<div class="frame anim" data-theme="${theme}" style="--ts:${ts};${h ? `height:${h}px;` : ''}display:flex;flex-direction:column;overflow:hidden;position:relative">
  <div class="mh"><button class="iconb" aria-label="Back">${ic('back')}</button><div class="tt"><b>Categories</b></div><button class="iconb" aria-label="Add category" style="color:var(--textSecondary)">${ic('add')}</button></div>
  <div class="seg" style="margin-top:12px" role="tablist">${tabs.map((t, i) => `<span class="${i === seg ? 'on' : ''}" role="tab" aria-selected="${i === seg}">${t}</span>`).join('')}</div>
  <div style="flex:1;overflow:hidden">${content}</div></div>`;
}
function build13() {
  const M = (o, cap, h = 820) => pair((t) => master(t, { h, ...o }), cap);
  const body = `<div class="doc">${topnav(0, '<a href="ux-theme-10-budget-plan.html">UX-THEME-10</a> <a href="notes-ux-theme-13.md">notes</a>')}
  <h1>UX-THEME-13: Master page (Categories) <span class="badge">v1 - In review</span></h1>
  <p class="lead">The master-list pattern shared by the other master pages (<code>MasterPageShell</code>, <code>MasterToggle</code>, <code>MasterSectionLabel</code>, <code>MasterIconRow</code>, <code>MasterStatGrid</code>): header with title and Add, segmented filter, section labels, grouped rows (parent, indented children with amount pills), and the add form. One-time rule for every master page: a consistent top-left Back arrow (48 dp, "Back") is added to the shell (FE-042); non-tab screens have no bottom nav. Roles only (+ proposed <code>chartBlue</code> in the colour picker). Text scale: rows wrap, pills drop under the title at 1.5x and above, the toggle wraps to two rows at 2.0x (FE-045).</p>
  <h2>1. List (All), with a row hover state</h2>${M({}, 'list')}
  <h2>2. Another segment, and empty</h2>${M({ seg: 3, state: 'empty' }, 'Custom tab, empty', 560)}
  <h2>3. Add category form: default and validation error</h2>${M({ state: 'form' }, 'form', 820)}${M({ state: 'form', err: true }, 'form with error', 820)}
  <h2>4. Large text (1.3)</h2>${M({ ts: 1.3 }, 'text scale 1.3', 900)}
  <h2>5. Redlines and roles</h2><div class="scroll"><table class="t"><tbody>
  <tr><td>Header</td><td>shell bar: <code>surface</code> + 1 px <code>border</code> bottom; Back 48 x 48 (new), title 18/900 <code>textPrimary</code>, Add icon button 48 x 48 <code>textSecondary</code> ("Add category")</td></tr>
  <tr><td>Segmented filter</td><td><code>MasterToggle</code>: track <code>field</code> (today black 22 %), 4 px padding, radius 12; selected segment <code>brand</code> + <code>onBrand</code>, unselected <code>textTertiary</code> 12/800 on the track; semantics tablist; segments are 40 px tall + 4 px padding</td></tr>
  <tr><td>Section label</td><td>11/900 uppercase <code>textTertiary</code>, 14 above / 8 below</td></tr>
  <tr><td>Icon row</td><td><code>MasterIconRow</code>: tile 38 (radius 10, tint 18 %, glyph tone rule), title 13/900, caption subtitle, trailing chevron <code>textTertiary</code> or an amount pill (tone tint + *Text label); child rows indented 24 px; divider <code>border</code>; min height 60; hover <code>cardHigh</code>, pressed accent 16 % over <code>cardHigh</code>, focus <code>focusRing</code> (inset)</td></tr>
  <tr><td>Form</td><td><code>BmTextField</code> for the name; Colour and Icon pickers as select fields (48 high); parent category select; colour swatches 32 px in 48 px targets, selected = 2 px <code>accentText</code> ring + check (colour never the only cue)</td></tr>
  <tr><td>Data colours</td><td>Category colours are user data. Proposal: store a palette key (red, amber, green, lavender, blue, brand) instead of a hex, so each key resolves to its dark and light variant (light uses the derived roles); a stored raw hex would render at the dark value in both themes. Decision needed (backend field)</td></tr></tbody></table></div></div>`;
  return shell({ title: 'BudgetMe Master Page Categories', body, extraCss: CSS });
}
module.exports = { build9, build10, build13 };
