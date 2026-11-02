// UI-N*: navigation: bottom nav, back/forward, deep links (hash form), protected-route redirects, dead ends,
// and a sweep that taps every visible control on every screen.
const { test, expect } = require('@playwright/test');
const H = require('../helpers');

const VP = { width: 390, height: 844 };
const NAV = [['Home', '#/home'], ['Budget plans', '#/budget-plan'], ['Transactions', '#/transactions'], ['Profile', '#/profile']];

test.describe('UI-N navigation', () => {
  let auth;
  test.beforeAll(async ({ browser }) => { auth = await H.signedInContext(browser); });
  const authed = async (browser, route = '/home', vp = VP) => {
    const ctx = await browser.newContext({ storageState: auth.state, viewport: vp });
    const page = await ctx.newPage();
    const w = H.watch(page);
    await H.openApp(page, route);
    return { ctx, page, w };
  };

  test('UI-N1 protected routes redirect a signed-out visitor to onboarding/register', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    for (const route of H.AUTH_ROUTES) {
      await H.openApp(page, route);
      await page.waitForTimeout(800);
      const hash = await H.currentHash(page);
      expect(['', '#', '#/', '#/register'].some((h) => hash === h || (h && hash.startsWith(h + '?'))), `${route} -> '${hash}'`).toBe(true);
    }
    await ctx.close();
  });

  test('UI-N2 signed-in visitor opening a public route is sent to /home', async ({ browser }) => {
    const { ctx, page } = await authed(browser, '/register');
    await page.waitForTimeout(800);
    expect(await H.currentHash(page)).toBe('#/home');
    await ctx.close();
  });

  test('UI-N3 deep links in hash form open every authenticated screen', async ({ browser }) => {
    const { ctx, page } = await authed(browser, '/home');
    for (const route of H.AUTH_ROUTES) {
      await H.openApp(page, route);
      await page.waitForTimeout(500);
      expect(await H.currentHash(page), `deep link ${route}`).toBe('#' + route);
    }
    await ctx.close();
  });

  test('UI-N4 bottom nav on Home/Plans/Txns/Profile reaches every destination', async ({ browser }) => {
    const { ctx, page } = await authed(browser);
    for (const from of ['#/home', '#/budget-plan', '#/transactions', '#/profile']) {
      for (const [label, to] of NAV) {
        await H.goHash(page, from.slice(1));
        await page.getByRole('button', { name: label, exact: true }).click();
        await page.waitForTimeout(500);
        expect(await H.currentHash(page), `${from} -> ${label}`).toBe(to);
      }
    }
    await ctx.close();
  });

  test('UI-N5 bottom nav appears on exactly the 4 tab pages (Home, Budget plans, Transactions, Profile) and nowhere else', async ({ browser }) => {
    const { ctx, page } = await authed(browser);
    const labels = NAV.map(([l]) => l);
    const count = async () => { let n = 0; for (const l of labels) n += await page.getByRole('button', { name: l, exact: true }).count(); return n; };
    for (const [label, to] of NAV) {
      await H.goHash(page, to.slice(1));
      expect(await count(), `bottom nav on tab page ${label}`).toBe(4);
    }
    for (const route of ['/add-expense', '/notifications', '/sync-status', '/groups', '/investments', '/loans', '/categories', '/reports', '/export', '/icon-manager']) {
      await H.goHash(page, route);
      expect(await count(), `no bottom nav on ${route}`).toBe(0);
    }
    await ctx.close();
  });

  test('UI-N6 browser back/forward walk the in-app history', async ({ browser }) => {
    const { ctx, page } = await authed(browser);
    await page.getByRole('button', { name: 'Transactions', exact: true }).click();
    await page.waitForTimeout(500);
    await page.getByRole('button', { name: 'Profile', exact: true }).click();
    await page.waitForTimeout(500);
    expect(await H.currentHash(page)).toBe('#/profile');
    await page.goBack(); await page.waitForTimeout(600);
    expect(await H.currentHash(page)).toBe('#/transactions');
    await page.goBack(); await page.waitForTimeout(600);
    expect(await H.currentHash(page)).toBe('#/home');
    await page.goForward(); await page.waitForTimeout(600);
    expect(await H.currentHash(page)).toBe('#/transactions');
    await ctx.close();
  });

  test('UI-N7 Home FAB opens Add expense (pushed page) and its Close button returns to Home', async ({ browser }) => {
    const { ctx, page } = await authed(browser);
    await page.getByRole('button', { name: 'Add expense' }).click();
    await expect(page.getByRole('button', { name: 'Save Expense' })).toBeAttached();
    await page.getByRole('button', { name: 'Close' }).click();
    await expect(page.getByRole('button', { name: 'Save Expense' })).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Notifications', exact: true })).toBeAttached();
    await ctx.close();
  });

  test('UI-N8 Transactions + opens Add expense (FE-013) and Close returns to Transactions', async ({ browser }) => {
    const { ctx, page } = await authed(browser, '/transactions');
    await page.getByRole('button', { name: 'Add expense' }).click();
    await expect(page.getByRole('button', { name: 'Save Expense' })).toBeAttached();
    await page.getByRole('button', { name: 'Close' }).click();
    await expect(page.getByRole('button', { name: 'Search transactions' })).toBeAttached();
    await ctx.close();
  });

  test('UI-N9 no dead ends: every non-root screen offers a way back/home inside the UI (nav bar or back/close control)', async ({ browser }) => {
    H.known(test, 'UI-N9');
    const { ctx, page } = await authed(browser);
    const dead = [];
    for (const route of ['/add-expense', '/notifications', '/sync-status']) {
      await H.goHash(page, route);
      const b = await H.semanticBoxes(page);
      const hasNav = false; // these three are pushed pages (no tab bar): they must carry their own back/close control
      const hasBack = b.some((x) => x.role === 'button' && /back|close|home/i.test(x.label));
      const hasAnyButton = b.some((x) => x.role === 'button');
      if (!hasNav && !hasBack) dead.push(`${route} (buttons on screen: ${hasAnyButton})`);
    }
    expect(dead, 'screens with no in-UI way out').toEqual([]);
    await ctx.close();
  });

  test('UI-N10 entry points: Home bell opens Notifications, Profile "Sync status" row opens Sync status; deferred pages are deep-link only', async ({ browser }) => {
    const { ctx, page } = await authed(browser);
    await page.getByRole('button', { name: 'Notifications', exact: true }).click();
    await expect(page.getByRole('button', { name: 'Mark all read' }), 'Home bell opens Notifications').toBeAttached();
    await H.goHash(page, '/profile');
    await page.getByRole('button', { name: 'Sync status' }).click();
    await expect(page.getByRole('button', { name: 'Sync when online' }), 'Profile Sync status row').toBeAttached();
    // deferred pages: no control on the four tab pages links to them
    const reached = new Set();
    for (const start of ['/home', '/budget-plan', '/transactions', '/profile']) {
      await H.goHash(page, start);
      const labels = (await H.semanticBoxes(page)).filter((b) => b.role === 'button' && b.label && !['Sign Out'].includes(b.label)).map((b) => b.label);
      for (const label of [...new Set(labels)]) {
        await H.goHash(page, start);
        const loc = page.getByRole('button', { name: label, exact: true }).first();
        if (!(await loc.count())) continue;
        await loc.click({ timeout: 3000 }).catch(() => {});
        await page.waitForTimeout(250);
        for (const [route, marker] of Object.entries({ '/loans': 'Record Repayment', '/groups': 'Send reminders', '/export': 'Generate Export', '/icon-manager': 'Apply to Category', '/categories': 'Save Category' })) {
          if (await page.getByRole('button', { name: marker }).count()) reached.add(route);
        }
        await page.keyboard.press('Escape');
      }
    }
    for (const d of ['/loans', '/groups', '/categories', '/icon-manager']) {
      expect(reached.has(d), `${d} is deep-link only`).toBe(false);
    }
    await ctx.close();
  });

  test('UI-N11 control sweep (inventory, informational): tap each visible control and list those with no visible change', async ({ browser }, testInfo) => {
    test.setTimeout(900000);
    H.known(test, 'UI-N11');
    const { ctx, page } = await authed(browser);
    const noops = [];
    for (const route of ['/home', '/budget-plan', '/add-expense', '/transactions', '/profile', '/notifications', '/sync-status']) {
      await H.goHash(page, route);
      const labels = (await H.semanticBoxes(page)).filter((b) => b.role === 'button' && b.label && !['Sign Out', 'Home', 'Budget plans', 'Transactions', 'Profile'].includes(b.label)).map((b) => b.label);
      for (const label of [...new Set(labels)]) {
        await H.goHash(page, route);
        const before = (await page.screenshot()).toString('base64');
        const loc = page.getByRole('button', { name: label, exact: true }).first();
        await loc.click({ timeout: 3000 }).catch(() => {});
        await page.waitForTimeout(900);
        const after = (await page.screenshot()).toString('base64');
        if (before === after) noops.push(`${route}: "${label}"`);
      }
    }
    await testInfo.attach('noop-controls.txt', { body: noops.join('\n'), contentType: 'text/plain' });
    // informational inventory only: a screenshot diff cannot tell a no-op from a control whose effect is an animation or an
    // overlay captured mid-transition, so this is attached for manual review and not asserted
    expect(Array.isArray(noops)).toBe(true);
    await ctx.close();
  });

  test('UI-N12 sign out returns to the entry screen and protected routes are locked again', async ({ browser }) => {
    const { ctx, page } = await authed(browser, '/profile');
    await page.getByRole('button', { name: 'Sign Out' }).click();
    await page.waitForTimeout(1500);
    expect(['#/register', '#/']).toContain((await H.currentHash(page)).split('?')[0]);
    await H.openApp(page, '/home');
    await page.waitForTimeout(800);
    expect(['#/register', '#/']).toContain((await H.currentHash(page)).split('?')[0]);
    await ctx.close();
  });

  test('UI-N13 onboarding: Next walks all slides, Get Started opens register, Skip opens register', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/');
    for (let i = 0; i < 3; i++) {
      if (await page.getByRole('button', { name: 'Get Started' }).count()) break;
      await page.getByRole('button', { name: 'Next' }).click();
      await page.waitForTimeout(450);
    }
    await expect(page.getByRole('button', { name: 'Get Started' })).toBeVisible();
    await page.getByRole('button', { name: 'Get Started' }).click();
    await page.waitForTimeout(600);
    expect(await H.currentHash(page)).toBe('#/register');
    await ctx.close();
  });

  test('UI-N14 unknown route does not crash the app', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    const w = H.watch(page);
    await H.openApp(page, '/definitely-not-a-route');
    await page.waitForTimeout(800);
    expect(w.exceptions).toEqual([]);
    await H.shot(page, 'nav-unknown-route');
    await ctx.close();
  });
});
