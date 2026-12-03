// Reads a `flutter test --reporter json` stream and prints GitHub annotations: failing tests per file and the first
// error messages, so a CI failure can be understood without opening the raw log.
const fs = require('fs');
const lines = fs.readFileSync(process.argv[2], 'utf8').split('\n');
const tests = {};
const suites = {};
const errors = {};
const prints = {};
for (const l of lines) {
  let e; try { e = JSON.parse(l); } catch { continue; }
  if (e.type === 'suite') suites[e.suite.id] = e.suite.path || '';
  if (e.type === 'testStart') tests[e.test.id] = { name: e.test.name, suite: e.test.suiteID };
  if (e.type === 'print') (prints[e.testID] = prints[e.testID] || []).push(e.message);
  if (e.type === 'error') (errors[e.testID] = errors[e.testID] || []).push(e.error);
}
const failed = Object.keys(errors);
if (failed.length === 0) process.exit(0);
const enc = (s) => s.replace(/%/g, '%25').replace(/\r/g, '').replace(/\n/g, '%0A');
const byFile = {};
for (const id of failed) {
  const t = tests[id]; if (!t) continue;
  const f = (suites[t.suite] || '(unknown)').replace(/^.*[\\/]frontend[\\/]/, '');
  byFile[f] = (byFile[f] || 0) + 1;
}
console.log('::error title=Failing test files::' + enc(Object.entries(byFile).sort((a, b) => b[1] - a[1])
  .map(([f, n]) => n + '  ' + f).join('\n').slice(0, 6000)));
let shown = 0;
const seen = new Set();
for (const id of failed) {
  const t = tests[id]; if (!t) continue;
  const detail = (prints[id] || []).join('\n').split('\n')
    .filter((x) => x.trim() && !/^[═=]+$/.test(x.trim())).slice(0, 14).join('\n');
  const msg = (detail || String(errors[id][0])).slice(0, 1200);
  const key = msg.slice(0, 160);
  if (seen.has(key)) continue;
  seen.add(key);
  console.log('::error title=' + enc(t.name.slice(0, 70)).replace(/[,:]/g, ';') + '::' + enc(msg));
  if (++shown >= 8) break;
}
