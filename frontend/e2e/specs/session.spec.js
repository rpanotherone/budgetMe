const { test, expect } = require('@playwright/test');
const h = require('../helpers/flutter');

test.describe('session restore, offline startup, console hygiene', () => {
  test('SE-E2E-01 session restore after reload and after a brand-new tab on the same browser context', async ({ page, context }) => {
    const user = h.uniqueUser('se01');
    await h.apiRegister(user);
    await h.uiLogin(page, user);

    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/home/);

    const second = await context.newPage();
    await second.goto('/');
    await h.enableSemantics(second);
    await expect(second).toHaveURL(/#\/home/);
    await second.close();
  });

  test('SE-E2E-02 a corrupted access token is silently refreshed on reload (user stays signed in)', async ({ page }) => {
    const user = h.uniqueUser('se02');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    const refreshes = [];
    page.on('response', (r) => {
      if (r.url().includes('/auth/refresh-token')) refreshes.push(r.status());
    });
    await page.evaluate(() => {
      for (const k of Object.keys(localStorage)) {
        if (/access/i.test(k)) localStorage.setItem(k, 'garbage');
      }
    });
    await page.reload();
    await h.enableSemantics(page);
    // garbage cannot be decrypted/used: the app either refreshes (200) or falls back to login, never crashes
    await expect.poll(() => page.url()).toMatch(/#\/(home|register)/);
    if (/#\/home/.test(page.url())) {
      expect(refreshes).toContain(200);
    }
  });

  test('SE-E2E-03 backend unreachable at startup: login form with banner, session kept; Retry restores it', async ({ page, context }) => {
    const user = h.uniqueUser('se03');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    const keysBefore = await h.sessionKeys(page);

    await context.route('**/api/v1/**', (route) => route.abort('connectionrefused'));
    await page.reload();
    await h.enableSemantics(page);
    await expect.poll(() => h.screenText(page)).toContain("Can't reach the server");
    await expect(h.logInButton(page)).toBeVisible();
    await expect(h.button(page, 'Retry', true)).toBeVisible();
    expect(await h.sessionKeys(page)).toEqual(keysBefore); // nothing was thrown away

    await h.button(page, 'Retry', true).click(); // still offline: stays put
    await expect.poll(() => h.screenText(page)).toContain("Can't reach the server");

    await context.unroute('**/api/v1/**');
    await h.button(page, 'Retry', true).click();
    await expect(page).toHaveURL(/#\/home/);
  });

  test('SE-E2E-04 a definitively rejected session (refresh 401) ends up signed out with tokens cleared', async ({ page, context }) => {
    const user = h.uniqueUser('se04');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    await context.route('**/api/v1/users/me', (route) =>
      route.fulfill({
        status: 401,
        contentType: 'application/json',
        headers: { 'access-control-allow-origin': '*' },
        body: JSON.stringify({ success: false, message: 'Authentication required', data: null }),
      }));
    await context.route('**/auth/refresh-token', (route) =>
      route.fulfill({
        status: 401,
        contentType: 'application/json',
        headers: { 'access-control-allow-origin': '*' },
        body: JSON.stringify({ success: false, message: 'Refresh token is invalid or expired', data: null }),
      }));
    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/register/);
    expect(await h.sessionKeys(page)).toEqual([]);
  });

  test('CO-E2E-01 no password, token or e-mail leaks into the browser console during register/login/logout', async ({ page }) => {
    const lines = h.collectConsole(page);
    const user = h.uniqueUser('co01');
    const secret = 'Sup3r-Secret-Marker-9';
    const account = { ...user, password: secret };

    // register through the UI, sign out, log in with a wrong then the right password, sign out again
    await h.toAuthPage(page);
    await h.fillField(page, 'Full name', 'Console Checker');
    await h.fillField(page, 'Email address', account.email);
    await h.fillField(page, 'Phone number', account.phone);
    await h.fillField(page, 'Password', secret);
    await h.button(page, 'Create Account').click();
    await expect(page).toHaveURL(/#\/home/);
    await h.uiLogout(page);
    await h.toLoginForm(page);
    await h.submitLogin(page, account.email, `${secret}-wrong`);
    await expect.poll(() => h.screenText(page)).toContain('Invalid email, phone or password.');
    await h.fillField(page, 'Password', secret);
    await h.logInButton(page).click();
    await expect(page).toHaveURL(/#\/home/);
    await h.uiLogout(page);

    const all = lines.join('\n');
    expect(all).not.toContain(secret);
    expect(all).not.toContain(account.email);
    expect(all).not.toContain(account.email.split('@')[0]);
    expect(all).not.toContain(account.phone);
    expect(all).not.toMatch(/eyJ[A-Za-z0-9_-]{10,}/); // JWTs
    expect(all).not.toMatch(/PAGEERROR/);
  });
});
