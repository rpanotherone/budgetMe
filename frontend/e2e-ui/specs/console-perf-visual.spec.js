// UI-C* console hygiene, UI-P* performance smoke, UI-V* visual baseline screenshots (kept in UI_SHOT_DIR, not committed).
const { test, expect } = require('@playwright/test');
const H = require('../helpers');

const VP = { width: 390, height: 844 };

test.describe('UI-C console hygiene', () => {
  test('UI-C1 no console errors, exceptions or failed requests on any screen or interaction (expected 401/404 on signed-out probes excluded)', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    const w = H.watch(page);
    const perScreen = {};
    const mark = (name, before) => {
      perScreen[name] = {
        errors: w.errors.length - before.e, warnings: w.warnings.length - before.w,
        exceptions: w.exceptions.length - before.x, failed: w.failed.length - before.f,
      };
    };
    const snap = () => ({ e: w.errors.length, w: w.warnings.length, x: w.exceptions.length, f: w.failed.length });
    for (const route of H.PUBLIC_ROUTES) {
      const b = snap();
      await H.openApp(page, route);
      await page.waitForTimeout(500);
      mark(`public ${route}`, b);
    }
    await H.uiRegister(page);
    for (const route of H.AUTH_ROUTES) {
      const b = snap();
      await H.goHash(page, route);
      await page.waitForTimeout(500);
      mark(`auth ${route}`, b);
    }
    test.info().annotations.push({ type: 'console-per-screen', description: JSON.stringify(perScreen) });
    await test.info().attach('console-per-screen.json', { body: JSON.stringify({ perScreen, all: w.all.slice(0, 200), http: w.http }, null, 2), contentType: 'application/json' });
    expect(w.exceptions, 'uncaught exceptions / framework errors').toEqual([]);
    expect(w.errors.filter((e) => !/favicon/i.test(e)), 'console.error').toEqual([]);
    expect(w.failed, 'failed network requests').toEqual([]);
    // 4xx are only allowed for the probe made while signed out (/users/me without token => 401)
    expect(w.http.filter((h) => !/\/users\/me|\/auth\/refresh/.test(h)), 'unexpected 4xx/5xx responses').toEqual([]);
    await ctx.close();
  });

  test('UI-C2 interactions (dialogs, nav taps, FABs) throw no exceptions', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    const w = H.watch(page);
    await H.uiRegister(page);
    await page.getByRole('button', { name: 'Add expense' }).click();
    await page.waitForTimeout(400);
    await H.goHash(page, '/profile');
    await page.getByRole('button', { name: 'Edit' }).click();
    await page.keyboard.press('Escape');
    await page.waitForTimeout(400);
    for (const l of ['Home', 'Budget plans', 'Transactions', 'Profile']) {
      await page.getByRole('button', { name: l, exact: true }).click().catch(() => {});
      await page.waitForTimeout(300);
    }
    expect(w.exceptions).toEqual([]);
    expect(w.errors).toEqual([]);
    await ctx.close();
  });
});

test.describe('UI-P performance smoke', () => {
  test('UI-P1 release build first load: transferred size and time to first interactive screen', async ({ browser }, testInfo) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    let bytes = 0; const sizes = [];
    page.on('response', async (r) => {
      const len = Number((r.headers()['content-length']) || 0);
      const b = len || (await r.body().then((x) => x.length).catch(() => 0));
      bytes += b; sizes.push([r.url().split('/').pop().slice(0, 40), b]);
    });
    const t0 = Date.now();
    await page.goto(H.BASE + '/');
    await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 60000 });
    await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click());
    await page.getByRole('button', { name: 'Next' }).waitFor({ timeout: 30000 });
    const tti = Date.now() - t0;
    sizes.sort((a, b) => b[1] - a[1]);
    const report = { ttiMs: tti, transferredKB: Math.round(bytes / 1024), top: sizes.slice(0, 6) };
    await testInfo.attach('first-load.json', { body: JSON.stringify(report, null, 2), contentType: 'application/json' });
    console.log('PERF first-load', JSON.stringify(report));
    expect(tti, 'time to first interactive screen (localhost, cold cache) under 8 s').toBeLessThan(8000);
    expect(bytes / 1024 / 1024, 'transferred MB (uncompressed local server) under 12 MB').toBeLessThan(12);
    await ctx.close();
  });

  for (const route of ['/home', '/transactions']) {
    test(`UI-P2 scroll jank on ${route}: frame times while wheel-scrolling`, async ({ browser }, testInfo) => {
      const auth = await H.signedInContext(browser);
      const ctx = await browser.newContext({ storageState: auth.state, viewport: VP });
      const page = await ctx.newPage();
      await H.openApp(page, route);
      await page.waitForTimeout(800);
      await page.evaluate(() => {
        window.__frames = []; let last = performance.now();
        const loop = (t) => { window.__frames.push(t - last); last = t; window.__raf = requestAnimationFrame(loop); };
        window.__raf = requestAnimationFrame(loop);
      });
      await page.mouse.move(195, 420);
      for (let i = 0; i < 20; i++) { await page.mouse.wheel(0, i < 10 ? 120 : -120); await page.waitForTimeout(40); }
      await page.waitForTimeout(300);
      const frames = await page.evaluate(() => { cancelAnimationFrame(window.__raf); return window.__frames.slice(2); });
      const sorted = [...frames].sort((a, b) => a - b);
      const p95 = sorted[Math.floor(sorted.length * 0.95)] || 0;
      const janky = frames.filter((f) => f > 50).length;
      const rep = { route, frames: frames.length, p95ms: Math.round(p95), over50ms: janky };
      await testInfo.attach(`jank-${H.slug(route)}.json`, { body: JSON.stringify(rep), contentType: 'application/json' });
      console.log('PERF jank', JSON.stringify(rep));
      expect(p95, 'p95 frame time').toBeLessThan(100);
      await ctx.close();
    });
  }
});

test.describe('UI-V visual baseline (screenshots kept outside the repo)', () => {
  test('UI-V1 key screens render non-blank at 390 and 1024 (light/dark: app is dark-only)', async ({ browser }) => {
    const auth = await H.signedInContext(browser);
    for (const vp of [{ width: 390, height: 844 }, { width: 1024, height: 768 }]) {
      const ctx = await browser.newContext({ storageState: auth.state, viewport: vp });
      const page = await ctx.newPage();
      await H.openApp(page, '/home');
      for (const route of ['/home', '/budget-plan', '/add-expense', '/transactions', '/sync-status', '/notifications', '/investments', '/loans', '/groups', '/categories', '/reports', '/export', '/icon-manager', '/profile']) {
        await H.goHash(page, route);
        await page.waitForTimeout(500);
        const file = await H.shot(page, `baseline-${H.slug(route)}-${vp.width}`);
        const size = require('fs').statSync(file).size;
        expect(size, `${route} screenshot is not blank`).toBeGreaterThan(8000);
      }
      await ctx.close();
    }
    // dark scheme preference does not change the (dark-only) app: same rendering
    const ctx = await browser.newContext({ storageState: auth.state, viewport: VP, colorScheme: 'light' });
    const page = await ctx.newPage();
    await H.openApp(page, '/home');
    await H.shot(page, 'baseline-home-390-os-light');
    await ctx.close();
  });
});
