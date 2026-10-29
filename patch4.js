const fs = require('fs');
const p = process.argv[2];
let c = fs.readFileSync(p, 'utf8');
c = c.replace("wide = false }) {", "wide = false, bare = false }) {");
c = c.replace("return `<div class=\"frame anim authf ${wide ? 'wide' : ''}\" data-theme=\"${theme}\" style=\"--ts:${ts}\">", "return `<div class=\"${bare ? 'authbare' : 'frame'} anim authf ${wide ? 'wide' : ''}\" ${bare ? '' : `data-theme=\"${theme}\"`} style=\"--ts:${ts}\">");
c = c.replace("const wideLock = (t) => `<div class=\"wideframe anim\" data-theme=\"${t}\"><div class=\"wcol\">${logLock(t).replace('frame anim authf', 'frame-x anim authf').replace('class=\"frame-x', 'style=\"border:0;border-radius:0;box-shadow:none\" class=\"frame-x')}</div></div>`;", "const wideLock = (t) => `<div class=\"wideframe anim\" data-theme=\"${t}\"><div class=\"wcol\">${screen({ theme: t, bare: true, banner: lockBanner(15), fields: field({ label: 'Email or phone', ph: '', value: U, icon: 'mail' }) + field({ label: 'Password', ph: '', value: 'x', icon: 'lock', password: true, trailing: eye() }), button: lockButton })}</div></div>`;");
c = c.replace("Dark frames use the dark a11y v1.1 values only where UX-THEME-1 v1.1 already proposes them (input border, caption, pill/link roles); the page itself introduces no new colour.", "Dark frames show today's dark values (the separate dark a11y v1.1 commit, see UX-THEME-1, changes input border, caption and focus only); the page introduces no new colour.");
c = c.replace(".authf.wide { width: 100%; }", ".authf.wide { width: 100%; }\n.authbare { color: var(--textPrimary); font-size: calc(var(--ts) * 14px); }");
fs.writeFileSync(p, c);
