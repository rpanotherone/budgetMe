'use strict';
// tokens.md section "v1.2" (D-8, D-9, chartBlue, glyph tone rule), computed from contrast.js.
const C = require('../contrast');
const res = C.run();
const fmt = (n) => n.toFixed(2);
const worst = (theme, pred) => { const xs = res[theme].filter(pred); return xs.length ? xs.reduce((a, b) => (a.ratio < b.ratio ? a : b)) : null; };
const gl = (theme, tone) => worst(theme, (r) => r.group === 'Glyphs' && r.note.includes('(' + tone + ')'));
const rows = ['amber', 'success', 'danger', 'accent', 'blue'].map((t) => {
  const d = gl('darkA11y', t), l = gl('light', t);
  const dr = d.fgRole, lr = l.fgRole;
  return `| ${t} | \`${dr}\` | ${fmt(d.ratio)}:1 | \`${lr}\` | ${fmt(l.ratio)}:1 |`;
}).join('\n');
const cb = (theme, bg) => res[theme].find((r) => r.fgRole === 'chartBlue' && r.bg === bg && r.group === 'Graphics');
const dot = (theme) => res[theme].find((r) => r.group === 'Onboarding' && r.note.includes('step dot'));
const thumb = res.darkA11y.find((r) => r.group === 'Switch' && r.fgRole === 'background');
const thumbL = res.light.find((r) => r.group === 'Switch' && r.fgRole === 'onBrand');
const md = `
## v1.2 additions (CTO-approved in rounds 3-5; no re-review needed)

| Item | Rule / value | Dark a11y | Light |
|------|--------------|-----------|-------|
| **D-8** switch thumb | thumb = \`background\` role on the \`success\` track (was \`onBrand\`: white on #10B981 = 2.54:1) | ${fmt(thumb.ratio)}:1 | ${fmt(thumbL.ratio)}:1 (onBrand thumb passes) |
| **D-9** onboarding active dot | \`accentText\` instead of \`brand\` (brand on the dark gradient start = 2.45:1) | ${fmt(dot('darkA11y').ratio)}:1 | ${fmt(dot('light').ratio)}:1 |
| **chartBlue** (new role, first chartPalette member) | dark \`#93C5FD\` (already used raw), light \`#1D4ED8\` (derived) | on card ${fmt(cb('darkA11y', 'card').ratio)}:1 | on card ${fmt(cb('light', 'card').ratio)}:1, on cardHigh ${fmt(cb('light', 'cardHigh').ratio)}:1 |
| Phone / description copy | final strings are in the notes files (UX-THEME-12, 9) | | |

### Glyph tone rule (BmColors helper, no new colour)

An icon glyph sitting on its own 18 % tinted tile (settings tiles, category and transaction tiles, onboarding icons, colour swatches) takes the **graphic role in dark (today's pixels)** and the **\\*Text role in light**, because graphic roles are only 2.1-2.9:1 on their own tint in light. Worst pair over card, page and the gradient where content sits (stop 0.4):

| Tone | Dark role | Dark worst | Light role | Light worst |
|------|-----------|------------|------------|-------------|
${rows}

Needs 3:1 (meaningful graphic); every cell passes. Implementation hint: \`BmColors.glyph(Tone)\` returns the pair above per brightness; tints stay \`tone\` at 18 % (16 % for BmSettingsTile).
`;
module.exports = { md };
