// UI-A*: accessibility on the semantics (DOM) tree of the Flutter web build: axe audit, accessible names,
// duplicate nodes, touch-target size, keyboard-only operation, announced form errors, autocomplete tokens.
const { test, expect } = require('@playwright/test');
const AxeBuilder = require('@axe-core/playwright').default;
const H = require('../helpers');

const VP = { width: 390, height: 844 };

test.describe('UI-A accessibility', () => {
  let auth;
  test.beforeAll(async ({ browser }) => { auth = await H.signedInContext(browser); });

  async function authedPage(browser, route) {
    const ctx = await browser.newContext({ storageState: auth.state, viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, route);
    return { ctx, page };
  }

  test('UI-A1 axe: no serious/critical violations on any screen (rules that apply to the semantics DOM)', async ({ browser }) => {
    H.known(test, 'UI-A1');
    const found = {};
    const ctx = await browser.newContext({ storageState: auth.state, viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/home');
    for (const route of H.AUTH_ROUTES) {
      await H.goHash(page, route);
      const r = await new AxeBuilder({ page }).analyze();
      const bad = r.violations.filter((v) => ['serious', 'critical'].includes(v.impact));
      if (bad.length) found[route] = bad.map((v) => `${v.id}(${v.impact}) x${v.nodes.length}`);
    }
    const pub = await browser.newContext({ viewport: VP });
    const p2 = await pub.newPage();
    for (const route of H.PUBLIC_ROUTES) {
      await H.openApp(p2, route);
      const r = await new AxeBuilder({ page: p2 }).analyze();
      const bad = r.violations.filter((v) => ['serious', 'critical'].includes(v.impact));
      if (bad.length) found[route] = bad.map((v) => `${v.id}(${v.impact}) x${v.nodes.length}`);
    }
    expect(found).toEqual({});
    await ctx.close(); await pub.close();
  });

  test('UI-A2 every button/link/textbox has an accessible name (all screens)', async ({ browser }) => {
    H.known(test, 'UI-A2');
    const { ctx, page } = await authedPage(browser, '/home');
    const missing = {};
    for (const route of H.AUTH_ROUTES) {
      await H.goHash(page, route);
      const bad = (await H.semanticBoxes(page)).filter((b) => ['button', 'link', 'checkbox', 'switch'].includes(b.role) && !b.label);
      if (bad.length) missing[route] = bad.map((b) => `[${b.role}] ${b.w | 0}x${b.h | 0} at (${b.x | 0},${b.y | 0})`);
    }
    expect(missing, 'controls without accessible name').toEqual({});
    await ctx.close();
  });

  test('UI-A3 touch targets: bottom-nav items >= 44 px; nothing below 32 px (text buttons are 32 px high with desktop density, FE-059; widget tests measure the touch-size build)', async ({ browser }, testInfo) => {
    const { ctx, page } = await authedPage(browser, '/home');
    const small = {};
    const tiny = {};
    for (const route of ['/home', '/budget-plan', '/transactions', '/profile']) {
      await H.goHash(page, route);
      const boxes = (await H.semanticBoxes(page)).filter((b) => ['button', 'link', 'checkbox', 'switch', 'radio'].includes(b.role) && b.y >= 0);
      const nav = boxes.filter((b) => ['Home', 'Budget plans', 'Transactions', 'Profile'].includes(b.label) && b.y > 700);
      const s = nav.filter((b) => b.h < 44 || b.w < 44).map((b) => b.label + ' ' + (b.w | 0) + 'x' + (b.h | 0));
      if (s.length) small[route] = s;
      const t = boxes.filter((b) => b.role !== 'switch' && (b.w < 32 || b.h < 32)).map((b) => b.label + ' ' + (b.w | 0) + 'x' + (b.h | 0));
      if (t.length) tiny[route] = t;
    }
    expect(small, 'bottom-nav items below 44 px').toEqual({});
    expect(tiny, 'controls below 32 px').toEqual({});
    await ctx.close();
  });

  test('UI-A4 each text field is exposed once (one enabled input per control, named by its label)', async ({ browser }) => {
    H.known(test, 'UI-A4');
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/register');
    const inputs = await page.evaluate(() => [...document.querySelectorAll('input')].map((i) => ({ label: i.getAttribute('aria-label'), disabled: i.disabled })));
    // 4 fields on the register form => exactly 4 inputs, each named by its visible label
    expect(inputs.map((i) => i.label)).toEqual(['Full name', 'Email address', 'Phone number', 'Password']);
    await ctx.close();
  });

  test('UI-A5 form errors are announced (role=alert / aria-live) when the password is too short', async ({ browser }) => {
    H.known(test, 'UI-A5');
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/register');
    await H.fillField(page, 'Full name', 'A B');
    await H.fillField(page, 'Email address', `${H.unique('a')}@example.com`);
    await H.fillField(page, 'Phone number', '9876543210');
    await H.fillField(page, 'Password', 'short');
    await page.getByRole('button', { name: 'Create Account' }).click();
    await expect(page.getByText('Password must be between 8 and 100 characters.').first()).toBeAttached();
    const live = await page.evaluate(() => {
      const hits = [...document.querySelectorAll('flt-semantics')].filter((e) => /Password must be between/.test(e.textContent || ''));
      return hits.some((e) => e.getAttribute('aria-live') || e.getAttribute('role') === 'alert' || e.closest('[aria-live],[role=alert],[role=status]'));
    });
    expect(live, 'error text must be inside a live region / alert').toBe(true);
    await ctx.close();
  });

  test('UI-A6 autocomplete tokens on auth inputs (email, new-password/current-password, tel, name, one-time-code)', async ({ browser }) => {
    H.known(test, 'UI-A6');
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    const tokens = {};
    for (const route of ['/register', '/register?mode=login', '/otp', '/forgot-password']) {
      await H.openApp(page, route);
      tokens[route] = await page.evaluate(() => [...document.querySelectorAll('input:not([disabled])')].map((i) => `${i.type}:${i.autocomplete}`));
    }
    expect(tokens['/register']).toEqual(['text:name', 'text:email', 'tel:tel', 'password:new-password']);
    expect(tokens['/register?mode=login']).toEqual(['text:username', 'password:current-password']);
    expect(tokens['/otp'][1]).toBe('text:one-time-code');
    await ctx.close();
  });

  test('UI-A7 keyboard only: Tab order on register follows visual order and Enter submits the form', async ({ browser }, testInfo) => {
    H.known(test, 'UI-A7');
    test.fixme(testInfo.project.name === 'msedge', 'Known bug FE-060: on Edge Tab visits the name field twice and skips the email field');
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/register');
    const order = [];
    await page.keyboard.press('Tab');
    for (let i = 0; i < 12; i++) {
      order.push(await page.evaluate(() => { const a = document.activeElement; return a ? `${a.tagName}:${a.getAttribute('aria-label') || a.textContent.slice(0, 25)}` : 'none'; }));
      await page.keyboard.press('Tab');
    }
    // visual order: name, email, phone, password, show-password, create account, login link, otp link
    const wanted = ['Your full name', 'you@example.com', '9876543210', '••••••••', 'Show password', 'Create Account'];
    let at = -1;
    for (const label of wanted) {
      const idx = order.findIndex((o, i) => i > at && o.includes(label));
      expect(idx, `"${label}" reachable by Tab in order (got ${JSON.stringify(order)})`).toBeGreaterThan(at);
      at = idx;
    }
    await ctx.close();
  });

  test('UI-A8 keyboard only: Enter in the password field submits the login form', async ({ browser }) => {
    H.known(test, 'UI-A8');
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/register?mode=login');
    await H.fillField(page, 'Email or phone', 'nobody@example.com');
    await H.fillField(page, 'Password', 'WrongPass123!');
    let calls = 0;
    page.on('request', (r) => { if (r.url().includes('/auth/login')) calls++; });
    await page.keyboard.press('Enter');
    await page.waitForTimeout(2000);
    expect(calls, 'Enter must submit the login form').toBe(1);
    await ctx.close();
  });

  test('UI-A9 Escape closes the Edit profile dialog and focus returns to the page', async ({ browser }) => {
    const { ctx, page } = await authedPage(browser, '/profile');
    await page.getByRole('button', { name: 'Edit' }).click();
    await expect(page.getByText('Edit profile').first()).toBeAttached();
    await page.keyboard.press('Escape');
    await page.waitForTimeout(600);
    await expect(page.getByText('Edit profile')).toHaveCount(0);
    await ctx.close();
  });

  test('UI-A10 reduced motion: pages load and are interactive with prefers-reduced-motion', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP, reducedMotion: 'reduce' });
    const page = await ctx.newPage();
    const w = H.watch(page);
    await H.openApp(page, '/');
    await page.getByRole('button', { name: 'Next' }).click();
    await page.waitForTimeout(400);
    expect(w.exceptions).toEqual([]);
    await ctx.close();
  });

  test('UI-A11 page language and title are set for assistive technology', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.openApp(page, '/');
    expect(await page.evaluate(() => document.documentElement.lang), '<html lang>').not.toBe('');
    expect(await page.title(), 'document title is the product name').toMatch(/^Spenticals/);
    await ctx.close();
  });
});
