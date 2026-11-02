// UI-D*: design-conformance capture. Screenshots of every built page per approved UX-THEME design (dark + light,
// 390 and 1024) are written to UI_SHOT_DIR as conf-<ux>-<state>-<theme>-<width>.png and compared by hand against
// design/theme/shots/ux<N>-<theme>.png (see docs/UI_DESIGN_CONFORMANCE.md). The spec itself only asserts that each
// screen renders (non-blank), so it is safe to run in any pipeline.
const { test, expect } = require('@playwright/test');
const fs = require('fs');
const H = require('../helpers');

for (const theme of ['dark', 'light']) {
  for (const width of [390, 1024]) {
    test(`UI-D1 conformance capture ${theme} @${width}`, async ({ browser }) => {
      test.setTimeout(300000);
      const vp = { width, height: width === 390 ? 844 : 800 };
      const snap = async (page, name) => {
        await page.waitForTimeout(500);
        const f = await H.shot(page, `conf-${name}-${theme}-${width}`);
        expect(fs.statSync(f).size, name).toBeGreaterThan(5000);
      };
      // public screens
      const pub = await browser.newContext({ viewport: vp, colorScheme: theme });
      const p = await pub.newPage();
      await H.openApp(p, '/'); await snap(p, 'ux3-onboarding-1');
      await p.getByRole('button', { name: 'Next' }).click(); await p.waitForTimeout(500); await snap(p, 'ux3-onboarding-2');
      await H.openApp(p, '/register'); await snap(p, 'ux4-register');
      await H.openApp(p, '/register?mode=login'); await snap(p, 'ux4-login');
      await H.fillField(p, 'Email or phone', 'x'); await H.fillField(p, 'Password', 'WrongPass123!');
      await p.getByRole('button', { name: 'Log In' }).click(); await p.waitForTimeout(1200); await snap(p, 'ux4-login-error');
      await H.openApp(p, '/register');
      await p.getByRole('button', { name: 'Create Account' }).click(); await p.waitForTimeout(600); await snap(p, 'ux4-register-errors');
      await H.openApp(p, '/otp'); await snap(p, 'ux5-otp');
      await H.openApp(p, '/forgot-password'); await snap(p, 'ux6-forgot');
      await pub.close();
      // authenticated screens
      const ctx = await browser.newContext({ viewport: vp, colorScheme: theme });
      const page = await ctx.newPage();
      await H.uiRegister(page);
      await snap(page, 'ux7-home');
      for (const [route, name] of [['/transactions', 'ux8-transactions'], ['/add-expense', 'ux9-add-expense'], ['/budget-plan', 'ux10-budget-plan'], ['/profile', 'ux11-profile'], ['/categories', 'ux13-categories'], ['/notifications', 'notifications'], ['/sync-status', 'sync-status']]) {
        await H.goHash(page, route); await snap(page, name);
      }
      await H.goHash(page, '/profile');
      await page.getByRole('button', { name: 'Edit' }).click(); await snap(page, 'ux12-edit-profile');
      await page.keyboard.press('Escape'); await page.waitForTimeout(400);
      await page.getByRole('button', { name: /Appearance/ }).click(); await snap(page, 'ux2-appearance-sheet');
      await ctx.close();
    });
  }
}
