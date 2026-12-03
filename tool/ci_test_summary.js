// Reads a `flutter test --reporter json` stream and prints GitHub annotations: failing tests per file and the first
// error messages, so a CI failure can be understood without opening the raw log.
const fs = require('fs');
const lines = fs.readFileSync(process.argv[2], 'utf8').split('\n');
const tests = {};
const errors = {};
for (const l of lines) {
  let e; try { e = JSON.parse(l); } catch { continue; }
  if (e.type === 'testStart') tests[e.test.id] = { name: e.test.name, url: e.test.url || '' };
  if (e.type === 'error') (errors[e.testID] = errors[e.testID] || []).push(e.error);
}
const enc = (s) => s.replace(/%/g, '%25').replace(/\r/g, '').replace(/\n/g, '%0A');
const byFile = {};
const failed = Object.keys(errors);
if (failed.length === 0) process.exit(0);
for (const id of failed) {
  const t = tests[id]; if (!t) continue;
  const f = t.url.replace(/^file:\/\/.*\/frontend\//, '') || '(loading)';
  byFile[f] = (byFile[f] || 0) + 1;
}
console.log('::error title=Failing test files::' + enc(Object.entries(byFile).sort((a, b) => b[1] - a[1])
  .map(([f, n]) => n + '  ' + f).join('\n').slice(0, 6000)));
let shown = 0;
const seenMsg = new Set();
for (const id of failed) {
  const t = tests[id]; if (!t) continue;
  const msg = String(errors[id][0]).split('\n').slice(0, 6).join('\n').slice(0, 700);
  const key = msg.slice(0, 120);
  if (seenMsg.has(key)) continue;
  seenMsg.add(key);
  console.log('::error title=' + enc(t.name.slice(0, 80)).replace(/,/g, ';') + '::' + enc(msg));
  if (++shown >= 8) break;
}
