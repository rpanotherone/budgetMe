const { test, expect } = require('@playwright/test');
const h = require('../helpers/flutter');

test.describe('login', () => {
  test('LI-E2E-01 login by email: lands on Home, session stored, reload keeps the session', async ({ page }) => {
    const user = h.uniqueUser('li01');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    expect((await h.sessionKeys(page)).length).toBeGreaterThan(0);

    await page.reload();
    await h.enableSemantics(page);
    await expect(page).toHaveURL(/#\/home/);
  });

  test('LI-E2E-02 login by phone number, then by email with mixed case and spaces', async ({ page }) => {
    const user = h.uniqueUser('li02');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.submitLogin(page, user.phone, user.password);
    await expect(page).toHaveURL(/#\/home/);
    await h.uiLogout(page);

    await h.toLoginForm(page);
    await h.submitLogin(page, `  ${user.email.toUpperCase()} `, user.password);
    await expect(page).toHaveURL(/#\/home/);
  });

  test('LI-E2E-03 wrong password: generic inline error, stays on login, stores nothing, retry works', async ({ page }) => {
    const user = h.uniqueUser('li03');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.submitLogin(page, user.email, 'Wrong-Pass-123');
    await expect.poll(() => h.screenText(page)).toContain('Invalid email, phone or password.');
    await expect(page).not.toHaveURL(/#\/home/);
    expect(await h.sessionKeys(page)).toEqual([]);

    await h.fillField(page, 'Password', user.password);
    await h.logInButton(page).click();
    await expect(page).toHaveURL(/#\/home/);
  });

  test('LI-E2E-04 unknown user gets exactly the same message as a wrong password (no enumeration)', async ({ page }) => {
    const user = h.uniqueUser('li04');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.submitLogin(page, user.email, 'Wrong-Pass-123');
    await expect.poll(() => h.screenText(page)).toContain('Invalid email, phone or password.');

    await h.fillField(page, 'Email or phone', `nobody-${user.email}`);
    await h.logInButton(page).click();
    await expect.poll(() => h.screenText(page)).toContain('Invalid email, phone or password.');
    expect(await h.screenText(page)).not.toMatch(/not found|no account|does not exist|inactive|banned/i);
  });

  test('LI-E2E-05 empty submit shows the server validation message inline, no navigation', async ({ page }) => {
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.logInButton(page).click();
    await expect.poll(() => h.screenText(page)).toMatch(/username.*(blank|empty)/i);
    await expect(page).not.toHaveURL(/#\/home/);
  });

  test('LI-E2E-06 register-mode password length validation message (client side)', async ({ page }) => {
    const user = h.uniqueUser('li06');
    await h.toAuthPage(page);
    await h.fillField(page, 'Full name', user.name);
    await h.fillField(page, 'Email address', user.email);
    await h.fillField(page, 'Password', 'short');
    await h.button(page, 'Create Account').click();
    await expect.poll(() => h.screenText(page)).toContain('Password must be between 8 and 100 characters.');
  });

  test('LI-E2E-07 protected routes redirect to the register/login page when signed out', async ({ page }) => {
    await h.toAuthPage(page); // marks onboarding as seen
    for (const route of ['profile', 'home', 'transactions', 'budget-plan']) {
      await h.openApp(page, route);
      await expect(page).toHaveURL(/#\/register/);
    }
  });

  test('LI-E2E-08 a signed-in user is never shown the login screen (register/otp/forgot -> Home)', async ({ page }) => {
    const user = h.uniqueUser('li08');
    await h.apiRegister(user);
    await h.uiLogin(page, user);
    for (const route of ['register', 'register?mode=login', 'otp', 'forgot-password']) {
      await h.openApp(page, route);
      await expect(page).toHaveURL(/#\/home/);
    }
  });

  test('LI-E2E-09 show/hide password toggle changes its accessible name', async ({ page }) => {
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.fillField(page, 'Password', 'abc12345');
    await expect(page.getByRole('button', { name: 'Show password' })).toBeVisible();
    await page.getByRole('button', { name: 'Show password' }).click();
    await expect(page.getByRole('button', { name: 'Hide password' })).toBeVisible();
    await page.getByRole('button', { name: 'Hide password' }).click();
    await expect(page.getByRole('button', { name: 'Show password' })).toBeVisible();
  });

  test('LI-E2E-10 OTP login (dev code): send -> verify -> Home', async ({ page }) => {
    const user = h.uniqueUser('li10');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.button(page, 'Use OTP').click();
    await h.fillField(page, 'Email or phone', user.email);
    await h.button(page, 'Send OTP').click();
    await expect.poll(() => h.screenText(page)).toMatch(/Development OTP: \d{6}/);
    const otp = (await h.screenText(page)).match(/Development OTP: (\d{6})/)[1];
    await h.fillField(page, 'OTP', otp);
    await h.button(page, 'Verify OTP').click();
    await expect(page).toHaveURL(/#\/home/);
  });

  test('LI-E2E-11 wrong OTP is rejected with the generic message and stays on the OTP page', async ({ page }) => {
    const user = h.uniqueUser('li11');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.button(page, 'Use OTP').click();
    await h.fillField(page, 'Email or phone', user.email);
    await h.button(page, 'Send OTP').click();
    await expect.poll(() => h.screenText(page)).toMatch(/Development OTP: \d{6}/);
    const otp = (await h.screenText(page)).match(/Development OTP: (\d{6})/)[1];
    await h.fillField(page, 'OTP', otp === '000000' ? '111111' : '000000');
    await h.button(page, 'Verify OTP').click();
    await expect.poll(() => h.screenText(page)).toContain('OTP is invalid or expired');
    await expect(page).not.toHaveURL(/#\/home/);
  });

  test('LI-E2E-12 password reset: new password logs in, old password is rejected', async ({ page }) => {
    const user = h.uniqueUser('li12');
    await h.apiRegister(user);
    await h.toAuthPage(page);
    await h.toLoginForm(page);
    await h.button(page, 'Forgot Password').click();
    await h.fillField(page, 'Email or phone', user.email);
    await h.button(page, 'Send Reset Token').click();
    await expect.poll(() => h.screenText(page)).toMatch(/Development reset token: [0-9a-f-]{36}/);
    const token = (await h.screenText(page)).match(/Development reset token: ([0-9a-f-]{36})/)[1];
    const newPw = 'BrandNew-Pass-456';
    await h.fillField(page, 'Reset token', token);
    await h.button(page, 'Continue').click(); // UX-THEME-6: token (step 2) then new password (step 3)
    await h.fillField(page, 'New password', newPw);
    await h.button(page, 'Reset Password').click();
    await expect(h.logInButton(page)).toBeVisible();

    await h.submitLogin(page, user.email, user.password); // old password
    await expect.poll(() => h.screenText(page)).toContain('Invalid email, phone or password.');
    await h.fillField(page, 'Password', newPw);
    await h.logInButton(page).click();
    await expect(page).toHaveURL(/#\/home/);
  });
});
