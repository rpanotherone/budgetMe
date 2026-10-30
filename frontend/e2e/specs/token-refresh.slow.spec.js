// SLOW + opt-in: needs a backend started with JWT_ACCESS_TOKEN_TTL_MINUTES=1 and E2E_SLOW=1 (see README.md).
const { test, expect } = require('@playwright/test');
const h = require('../helpers/flutter');

test.describe('expired access token auto-refresh (slow)', () => {
  test.skip(!process.env.E2E_SLOW, 'slow spec: set E2E_SLOW=1 and run the backend with JWT_ACCESS_TOKEN_TTL_MINUTES=1');
  test.setTimeout(240_000);

  test('SE-E2E-05 after the 1-minute access token expires, a reload refreshes silently and stays signed in', async ({ page }) => {
    const user = h.uniqueUser('slow1');
    await h.apiRegister(user);

    let expiresAt = null;
    page.on('response', async (r) => {
      if (r.url().endsWith('/auth/login') && r.status() === 200) {
        expiresAt = new Date((await r.json()).data.accessTokenExpiresAt).getTime();
      }
    });
    await h.uiLogin(page, user);
    expect(expiresAt, 'login response seen').not.toBeNull();
    const ttlMs = expiresAt - Date.now();
    test.skip(ttlMs > 90_000, `backend access token TTL is ${Math.round(ttlMs / 1000)}s; start it with JWT_ACCESS_TOKEN_TTL_MINUTES=1`);

    const seen = [];
    page.on('response', (r) => {
      const u = r.url();
      if (u.includes('/auth/refresh-token') || u.includes('/users/me')) seen.push(`${r.status()} ${u.split('/api/v1')[1]}`);
    });
    // wait (poll, no fixed sleep) until the access token is really expired
    await expect.poll(() => Date.now() > expiresAt + 2000, { timeout: 120_000, intervals: [1000] }).toBe(true);

    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/home/);
    // sequence: /users/me with the expired token -> 401, refresh -> 200, retry /users/me -> 200
    expect(seen).toContain('401 /users/me');
    expect(seen).toContain('200 /auth/refresh-token');
    expect(seen.filter((s) => s === '200 /users/me').length).toBeGreaterThan(0);
  });

  test('SE-E2E-06 expired access token AND logged out elsewhere: reload ends signed out (refresh rejected)', async ({ page }) => {
    const user = h.uniqueUser('slow2');
    await h.apiRegister(user);
    let expiresAt = null;
    let refreshToken = null;
    page.on('response', async (r) => {
      if (r.url().endsWith('/auth/login') && r.status() === 200) {
        const d = (await r.json()).data;
        expiresAt = new Date(d.accessTokenExpiresAt).getTime();
        refreshToken = d.refreshToken;
      }
    });
    await h.uiLogin(page, user);
    test.skip(expiresAt - Date.now() > 90_000, 'backend access token TTL must be 1 minute');
    // "another device" revokes this very session
    expect((await h.apiPost('/auth/logout', { refreshToken })).status).toBe(200);
    await expect.poll(() => Date.now() > expiresAt + 2000, { timeout: 120_000, intervals: [1000] }).toBe(true);

    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/register/);
    expect(await h.sessionKeys(page)).toEqual([]);
  });
});
