'use strict';
// helper: node design/theme/tracker.js set <ID> <version> <status> | round <date> <ids> <round> <reviewer> <verdict> <feedback> <response>
const fs = require('fs');
const f = require('path').join(__dirname, '..', '..', 'UIUX_REVIEW_TRACKER.md');
let t = fs.readFileSync(f, 'utf8');
const nl = t.includes('\r\n') ? '\r\n' : '\n';
const [cmd, ...a] = process.argv.slice(2);
if (cmd === 'set') {
  const [id, ver, st] = a;
  t = t.split(/\r?\n/).map((l) => { if (!l.startsWith(`| ${id} |`)) return l; const c = l.split('|'); c[4] = ` ${ver} `; c[5] = ` ${st} `; c[6] = ' UI/UX Designer '; return c.join('|'); }).join(nl);
} else if (cmd === 'round') {
  const row = `| ${a.join(' | ')} |`;
  t = t.replace(/(\| Date \| Design ID[^\n]*\n\|[-| ]+\n(?:\|[^\n]*\n)*)/, (m) => m.replace(/\r?\n$/, '') + nl + row + nl);
}
fs.writeFileSync(f, t);
