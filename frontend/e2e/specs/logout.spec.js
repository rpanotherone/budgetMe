const { test, expect } = require('@playwright/test');
const h = require('../helpers/flutter');

test.describe('logout', () => {
  test('LO-E2E-01 Sign Out calls the API once, clears the stored session, redirects to login', async ({ page }) => {
    const user = h.uniqueUser('lo01');
    await h.apiRegister(user);
    const logoutCalls = [];
    page.on('request', (r) => {
      if (r.url().includes('/auth/logout')) logoutCalls.push(r.postData());
    });
    await h.uiLogin(page, user);
    expect((await h.sessionKeys(page)).length).toBeGreaterThan(0);

    await h.uiLogout(page);

    expect(logoutCalls).toHaveLength(1);
    expect(await h.sessionKeys(page)).toEqual([]);
    // the onboarding flag is the only app data left behind
    // (the bare `FlutterSecureStorage` key is the web encryption key, not session data)
    const left = Object.keys(await h.storageDump(page));
    expect(left.filter((k) => !/onboarding/i.test(k) && k !== 'FlutterSecureStorage')).toEqual([]);
    await expect(page).toHaveURL(/#\/register/);
  });

  test('LO-E2E-02 the revoked refresh token is dead on the server (401); other sessions survive', async ({ page }) => {
    const user = h.uniqueUser('lo02');
    const reg = await h.apiRegister(user);
    let logoutBody = null;
    page.on('request', (r) => {
      if (r.url().includes('/auth/logout')) logoutBody = JSON.parse(r.postData());
    });
    await h.uiLogin(page, user);
    await h.uiLogout(page);
    expect(logoutBody.refreshToken).toBeTruthy();

    expect((await h.apiPost('/auth/refresh-token', { refreshToken: logoutBody.refreshToken })).status).toBe(401);
    expect((await h.apiPost('/auth/refresh-token', { refreshToken: reg.refreshToken })).status).toBe(200);
  });

  test('LO-E2E-03 after logout back/deep links cannot reach protected pages; reload stays signed out', async ({ page }) => {
    const user = h.uniqueUser('lo03');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    await h.uiLogout(page);

    await page.goBack().catch(() => {});
    if (!h.onApp(page)) {
      await page.goto('/'); // history had no earlier app entry (we left the app): come back
    }
    await h.enableSemantics(page);
    await expect(page).not.toHaveURL(/#\/(home|profile|transactions)/);

    for (const route of ['profile', 'home']) {
      await h.openApp(page, route);
      await expect(page).toHaveURL(/#\/register/);
    }
    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/register/);
    expect(await h.sessionKeys(page)).toEqual([]);
  });

  test('LO-E2E-04 logout, then login as a DIFFERENT user shows the new account (no stale profile)', async ({ page }) => {
    const a = h.uniqueUser('lo04a');
    const b = h.uniqueUser('lo04b');
    await h.apiRegister(a);
    await h.apiRegister(b);
    await h.uiLogin(page, a);
    await h.button(page, 'Profile').first().click();
    await expect.poll(() => h.screenText(page)).toContain(a.email);
    await h.button(page, 'Sign Out').click();
    await expect(page).toHaveURL(/#\/register/);

    await h.toLoginForm(page);
    await h.submitLogin(page, b.email, b.password);
    await expect(page).toHaveURL(/#\/home/);
    await h.button(page, 'Profile').first().click();
    await expect.poll(() => h.screenText(page)).toContain(b.email);
    expect(await h.screenText(page)).not.toContain(a.email);
  });

  test('LO-E2E-05 logout while the backend is down still clears local state and signs out', async ({ page, context }) => {
    const user = h.uniqueUser('lo05');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    await context.route('**/api/v1/**', (route) => route.abort('connectionrefused'));
    await h.uiLogout(page);
    expect(await h.sessionKeys(page)).toEqual([]);
    await expect(page).toHaveURL(/#\/register/);
    await context.unroute('**/api/v1/**');
  });

  test('LO-E2E-06 logout when the API answers 503 behaves the same', async ({ page, context }) => {
    const user = h.uniqueUser('lo06');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    await context.route('**/auth/logout', (route) =>
      route.fulfill({
        status: 503,
        contentType: 'application/json',
        headers: { 'access-control-allow-origin': '*' },
        body: JSON.stringify({ success: false, message: 'Service temporarily unavailable. Please try again later.', data: null }),
      }));
    await h.uiLogout(page);
    expect(await h.sessionKeys(page)).toEqual([]);
  });
});
