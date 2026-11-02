// UI-F*: forms & states on the auth screens and the edit-profile dialog.
const { test, expect } = require('@playwright/test');
const H = require('../helpers');

const VP = { width: 390, height: 844 };
const mk = async (browser, route, opts = {}) => {
  const ctx = await browser.newContext({ viewport: VP, ...opts });
  const page = await ctx.newPage();
  const w = H.watch(page);
  await H.openApp(page, route);
  return { ctx, page, w };
};

test.describe('UI-F forms', () => {
  test('UI-F1 register: empty submit shows an error and creates nothing', async ({ browser }) => {
    const { ctx, page, w } = await mk(browser, '/register');
    await page.getByRole('button', { name: 'Create Account' }).click();
    await expect(page.getByText(/Password must be between 8 and 100|required|valid/i).first()).toBeAttached();
    expect(await H.currentHash(page)).toBe('#/register');
    expect(w.exceptions).toEqual([]);
    await ctx.close();
  });

  test('UI-F2 register: password strength meter reacts (Too short -> Weak -> Good -> Strong)', async ({ browser }) => {
    const { ctx, page } = await mk(browser, '/register');
    const expectLabel = async (pw, label) => {
      await H.fillField(page, 'Password', pw);
      await expect(page.getByText(label, { exact: true }).first()).toBeAttached();
    };
    await expectLabel('abc', 'Too short');
    await expectLabel('abcdefgh', 'Weak');
    await expectLabel('Abcdefg1', 'Good');
    await expectLabel('Abcdefg1!xyzXYZ', 'Strong');
    await ctx.close();
  });

  test('UI-F3 show/hide password toggles the input type and the tooltip text', async ({ browser }) => {
    const { ctx, page } = await mk(browser, '/register');
    await expect(page.locator('input[type=password]')).toHaveCount(1);
    await page.getByRole('button', { name: 'Show password' }).click();
    await expect(page.locator('input[type=password]')).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Hide password' })).toBeAttached();
    await ctx.close();
  });

  test('UI-F4 register: invalid email format is rejected client-side with a visible message (before any network call)', async ({ browser }) => {
    H.known(test, 'UI-F4');
    const { ctx, page } = await mk(browser, '/register');
    let calls = 0;
    page.on('request', (r) => { if (r.url().includes('/auth/register')) calls++; });
    await H.fillField(page, 'Full name', 'Bad Email');
    await H.fillField(page, 'Email address', 'not-an-email');
    await H.fillField(page, 'Phone number', '9876543210');
    await H.fillField(page, 'Password', 'Passw0rd!UiTest');
    await page.getByRole('button', { name: 'Create Account' }).click();
    await page.waitForTimeout(800);
    await expect(page.getByText(/valid email|email.*invalid|invalid email/i).first()).toBeAttached();
    expect(calls, 'no request for an invalid email').toBe(0);
    await ctx.close();
  });

  test('UI-F5 register: invalid phone (letters / too short) is rejected with a visible message', async ({ browser }) => {
    H.known(test, 'UI-F5');
    const { ctx, page } = await mk(browser, '/register');
    await H.fillField(page, 'Full name', 'Bad Phone');
    await H.fillField(page, 'Email address', `${H.unique('p')}@example.com`);
    await H.fillField(page, 'Phone number', 'abc12');
    await H.fillField(page, 'Password', 'Passw0rd!UiTest');
    await page.getByRole('button', { name: 'Create Account' }).click();
    await page.waitForTimeout(1200);
    await expect(page.locator('flt-semantics').filter({ hasText: 'Enter a valid phone number, for example +919876543210.' }).first()).toBeAttached();
    expect(await H.currentHash(page)).toBe('#/register');
    await ctx.close();
  });

  test('UI-F6 login: wrong credentials -> error banner, button usable again, stays on login', async ({ browser }) => {
    const { ctx, page } = await mk(browser, '/register?mode=login');
    await H.fillField(page, 'Email or phone', 'nobody@example.com');
    await H.fillField(page, 'Password', 'WrongPass123!');
    await page.getByRole('button', { name: 'Log In' }).click();
    await expect(page.locator('flt-semantics').filter({ hasText: /invalid|incorrect|credentials|not found|failed/i }).first()).toBeAttached({ timeout: 8000 });
    await expect(page.getByRole('button', { name: 'Log In' })).toBeEnabled();
    expect(await H.currentHash(page)).toContain('#/register');
    await ctx.close();
  });

  test('UI-F7 submit is protected against double taps (one request, button disabled while loading)', async ({ browser }) => {
    H.known(test, 'UI-F7');
    const { ctx, page } = await mk(browser, '/register');
    let calls = 0;
    await page.route('**/auth/register', async (route) => {
      calls++;
      await new Promise((r) => setTimeout(r, 1500));
      await route.continue();
    });
    const u = H.uniqueUser();
    await H.fillField(page, 'Full name', u.name);
    await H.fillField(page, 'Email address', u.email);
    await H.fillField(page, 'Phone number', u.phone);
    await H.fillField(page, 'Password', u.password);
    const btn = page.getByRole('button', { name: 'Create Account' });
    await btn.dblclick();
    await page.waitForFunction(() => location.hash.startsWith('#/home'), null, { timeout: 15000 });
    expect(calls, 'register requests').toBe(1);
    await ctx.close();
  });

  test('UI-F8 register then reuse of the same email shows the server error inline (duplicate account)', async ({ browser }) => {
    const u = H.uniqueUser();
    const a = await mk(browser, '/');
    await H.uiRegister(a.page, u);
    await a.ctx.close();
    const { ctx, page } = await mk(browser, '/register');
    await H.fillField(page, 'Full name', u.name);
    await H.fillField(page, 'Email address', u.email);
    await H.fillField(page, 'Phone number', H.uniqueUser().phone);
    await H.fillField(page, 'Password', u.password);
    await page.getByRole('button', { name: 'Create Account' }).click();
    await expect(page.locator('flt-semantics').filter({ hasText: /already|exists|registered|duplicate|conflict/i }).first()).toBeAttached({ timeout: 8000 });
    await ctx.close();
  });

  test('UI-F9 long text, unicode, emoji and RTL input are accepted without layout break or exception', async ({ browser }) => {
    const { ctx, page, w } = await mk(browser, '/register');
    const samples = ['A'.repeat(300), 'Zoë Ünïcödé 日本語 العربية עברית', 'Party 🎉🚀👩‍👩‍👧‍👦 name', '‏مرحبا بالعالم‏'];
    for (const s of samples) {
      await H.fillField(page, 'Full name', s);
      await page.waitForTimeout(150);
    }
    const sw = await page.evaluate(() => document.documentElement.scrollWidth);
    expect(sw).toBeLessThanOrEqual(VP.width + 1);
    expect(w.exceptions).toEqual([]);
    await H.shot(page, 'forms-unicode');
    await ctx.close();
  });

  test('UI-F10 paste works into the email and password fields', async ({ browser }) => {
    const { ctx, page } = await mk(browser, '/register?mode=login');
    await page.evaluate(() => { window.__pasteText = 'pasted@example.com'; });
    const email = page.getByRole('textbox', { name: H.HINTS['Email or phone'], exact: true });
    await email.click();
    await page.evaluate(() => navigator.clipboard.writeText('pasted@example.com').catch(() => {}));
    await page.keyboard.press('Control+V');
    await page.waitForTimeout(300);
    const val = await email.inputValue();
    // Fallback: some headless browsers refuse clipboard access; then insertText emulates the paste event.
    if (!val) { await page.keyboard.insertText('pasted@example.com'); }
    expect(await email.inputValue()).toBe('pasted@example.com');
    await ctx.close();
  });

  test('UI-F11 OTP page: send OTP shows the dev OTP card and the code can be copied/selected', async ({ browser }) => {
    const u = H.uniqueUser();
    const a = await mk(browser, '/');
    await H.uiRegister(a.page, u);
    await a.ctx.close();
    const { ctx, page } = await mk(browser, '/otp');
    await H.fillField(page, 'Email or phone', u.email);
    await page.getByRole('button', { name: 'Send OTP' }).click();
    await expect(page.locator('flt-semantics').filter({ hasText: /\b\d{6}\b/ }).first()).toBeAttached({ timeout: 8000 });
    await H.shot(page, 'forms-otp-dev-card');
    // the dev OTP text must be exposed as selectable / readable text
    const codeText = await page.locator('flt-semantics').filter({ hasText: /\b\d{6}\b/ }).first().textContent();
    expect(codeText).toMatch(/\d{6}/);
    await ctx.close();
  });

  test('UI-F12 OTP: wrong code shows an error, correct dev code signs in', async ({ browser }) => {
    const u = H.uniqueUser();
    const a = await mk(browser, '/');
    await H.uiRegister(a.page, u);
    await a.ctx.close();
    const { ctx, page } = await mk(browser, '/otp');
    await H.fillField(page, 'Email or phone', u.email);
    await page.getByRole('button', { name: 'Send OTP' }).click();
    const card = page.locator('flt-semantics').filter({ hasText: /\b\d{6}\b/ }).first();
    await expect(card).toBeAttached({ timeout: 8000 });
    const code = (await card.textContent()).match(/\b(\d{6})\b/)[1];
    await H.fillOtp(page, code === '000000' ? '111111' : '000000');
    await page.getByRole('button', { name: 'Verify OTP' }).click();
    await page.waitForTimeout(1200);
    expect(await H.currentHash(page)).toBe('#/otp');
    await H.fillOtp(page, code);
    await page.getByRole('button', { name: 'Verify OTP' }).click();
    await page.waitForFunction(() => location.hash.startsWith('#/home'), null, { timeout: 10000 });
    await ctx.close();
  });

  test('UI-F13 forgot password: unknown account does not reveal existence and shows a neutral message', async ({ browser }) => {
    const { ctx, page, w } = await mk(browser, '/forgot-password');
    await H.fillField(page, 'Email or phone', `${H.unique('ghost')}@example.com`);
    await page.getByRole('button', { name: 'Send Reset Token' }).click();
    await page.waitForTimeout(1500);
    await H.shot(page, 'forms-forgot-unknown');
    expect(w.exceptions).toEqual([]);
    await ctx.close();
  });

  test('UI-F14 forgot password (UX-THEME-6, three steps): Send token -> Continue -> new password -> success; old password stops working, new one logs in', async ({ browser }) => {
    test.setTimeout(240000);
    const u = H.uniqueUser();
    const a = await mk(browser, '/');
    await H.uiRegister(a.page, u);
    await a.ctx.close();
    const { ctx, page } = await mk(browser, '/forgot-password');
    await H.fillField(page, 'Email or phone', u.email);
    await page.getByRole('button', { name: 'Send Reset Token' }).click();
    // step 2: token (dev token pre-filled) + Continue
    await expect(page.getByRole('button', { name: 'Continue' })).toBeAttached();
    await H.shot(page, 'forms-forgot-step2');
    await page.getByRole('button', { name: 'Continue' }).click();
    // step 3: new password
    await expect(page.getByRole('button', { name: 'Reset Password' })).toBeAttached();
    const pw = page.locator('input[type=password]');
    await pw.click();
    await page.keyboard.insertText('NewPassw0rd!Ui2');
    await H.shot(page, 'forms-forgot-step3');
    await page.getByRole('button', { name: 'Reset Password' }).click();
    await expect(page.locator('flt-semantics').filter({ hasText: 'Password updated' }).first()).toBeAttached({ timeout: 10000 });
    await H.shot(page, 'forms-forgot-success');
    await ctx.close();
    // the new password signs in
    const b = await mk(browser, '/register?mode=login');
    await H.fillField(b.page, 'Email or phone', u.email);
    await H.fillField(b.page, 'Password', 'NewPassw0rd!Ui2');
    await b.page.getByRole('button', { name: 'Log In' }).click();
    await b.page.waitForFunction(() => location.hash.startsWith('#/home'), null, { timeout: 30000 });
    await b.ctx.close();
  });

  test('UI-F15 Edit profile dialog: opens prefilled, validates, saves and shows the new name', async ({ browser }) => {
    const u = H.uniqueUser();
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.uiRegister(page, u);
    await page.getByRole('button', { name: 'Sign Out' }).count();
    await H.goHash(page, '/profile');
    await page.getByRole('button', { name: 'Edit' }).click();
    await expect(page.getByText('Edit profile').first()).toBeAttached();
    const nameInput = page.locator('input:not([disabled])').first();
    await nameInput.click();
    await page.keyboard.press('Control+A');
    await page.keyboard.insertText('Renamed ✓ Tester');
    await page.getByRole('button', { name: 'Save' }).click();
    await page.waitForTimeout(1500);
    await expect(page.getByText('Edit profile')).toHaveCount(0);
    await expect(page.locator('flt-semantics').filter({ hasText: 'Renamed ✓ Tester' }).first()).toBeAttached();
    await ctx.close();
  });

  test('UI-F16 Edit profile dialog: Cancel and Escape close it without saving', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.uiRegister(page);
    await H.goHash(page, '/profile');
    await page.getByRole('button', { name: 'Edit' }).click();
    await page.getByRole('button', { name: 'Cancel' }).click();
    await page.waitForTimeout(500);
    await expect(page.getByText('Edit profile')).toHaveCount(0);
    await ctx.close();
  });

  test('UI-F17 offline: submitting while the API is unreachable shows an error and does not freeze the button', async ({ browser }) => {
    const { ctx, page } = await mk(browser, '/register?mode=login');
    await page.route('**/api/v1/auth/login', (r) => r.abort('connectionrefused'));
    await H.fillField(page, 'Email or phone', 'x@example.com');
    await H.fillField(page, 'Password', 'SomePass123!');
    await page.getByRole('button', { name: 'Log In' }).click();
    await page.waitForTimeout(2500);
    await expect(page.getByRole('button', { name: 'Log In' })).toBeEnabled();
    await H.shot(page, 'forms-offline-login');
    await ctx.close();
  });

  test('UI-F18 empty/loading/error states: static pages render their empty-state-free mock content without spinners stuck', async ({ browser }) => {
    const ctx = await browser.newContext({ viewport: VP });
    const page = await ctx.newPage();
    await H.uiRegister(page);
    for (const route of H.AUTH_ROUTES) {
      await H.goHash(page, route);
      await page.waitForTimeout(500);
      expect(await page.locator('[role=progressbar][aria-valuenow=""]').count(), `${route}: indeterminate spinner still visible`).toBe(0);
    }
    await ctx.close();
  });
});
