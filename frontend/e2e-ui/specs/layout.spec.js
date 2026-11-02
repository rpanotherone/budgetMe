// UI-L*: layout & responsiveness of every screen at 8 widths + landscape, soft keyboard, scroll-to-end.
// Release builds do not print "RenderFlex overflowed", so overflow is checked geometrically (semantics boxes
// outside the viewport / overlapping controls / horizontal page scroll). The Flutter widget tests
// (frontend/test/ui/layout_matrix_test.dart) are the authoritative RenderFlex-overflow check.
const { test, expect } = require('@playwright/test');
const H = require('../helpers');

const VIEWPORTS = [...H.WIDTHS.map((w) => ({ w, h: w >= 1024 ? 900 : 844 })), { w: 844, h: 390, tag: 'landscape' }];

async function checkLayout(page, route, vp) {
  const issues = [];
  const m = await page.evaluate(() => ({
    sw: document.documentElement.scrollWidth, iw: window.innerWidth,
  }));
  if (m.sw > m.iw + 1) issues.push(`horizontal page scroll (${m.sw} > ${m.iw})`);
  const boxes = await H.semanticBoxes(page);
  for (const b of boxes) {
    if (b.w > 0 && (b.right > vp.w + 2 || b.x < -2)) {
      issues.push(`semantics box outside viewport: [${b.role}] "${b.label}" x=${b.x | 0} right=${b.right | 0}`);
    }
  }
  const ctl = boxes.filter((b) => ['button', 'link', 'checkbox', 'switch'].includes(b.role) && b.h > 0 && b.y >= 0 && b.bottom <= vp.h && !['Add expense', 'Home', 'Budget plans', 'Transactions', 'Profile'].includes(b.label)); // FAB floats over content; fixed nav is checked by UI-L4 // the FAB floats over scrolling content by design
  for (let i = 0; i < ctl.length; i++) {
    for (let j = i + 1; j < ctl.length; j++) {
      const a = ctl[i], c = ctl[j];
      const ix = Math.min(a.right, c.right) - Math.max(a.x, c.x);
      const iy = Math.min(a.bottom, c.bottom) - Math.max(a.y, c.y);
      if (ix > 4 && iy > 4) {
        const contains = (p, q) => p.x <= q.x + 1 && p.right >= q.right - 1 && p.y <= q.y + 1 && p.bottom >= q.bottom - 1;
        if (!contains(a, c) && !contains(c, a)) issues.push(`controls overlap: "${a.label}" / "${c.label}"`);
      }
    }
  }
  return issues;
}

test.describe('UI-L1/L2 responsive layout', () => {
  let auth;
  test.beforeAll(async ({ browser }) => { auth = await H.signedInContext(browser); });

  for (const vp of VIEWPORTS) {
    const tag = vp.tag || `${vp.w}px`;
    test(`UI-L1 authenticated screens @${tag}`, async ({ browser }) => {
      const ctx = await browser.newContext({ storageState: auth.state, viewport: { width: vp.w, height: vp.h } });
      const page = await ctx.newPage();
      const w = H.watch(page);
      await H.openApp(page, '/home');
      const all = {};
      for (const route of H.AUTH_ROUTES) {
        await H.goHash(page, route);
        await page.waitForTimeout(400);
        await H.shot(page, `layout-${H.slug(route)}-${tag}`);
        const issues = await checkLayout(page, route, vp);
        if (issues.length) all[route] = issues;
      }
      expect(w.exceptions, 'uncaught exceptions').toEqual([]);
      expect(all, 'layout issues per route').toEqual({});
      await ctx.close();
    });

    test(`UI-L1 public screens @${tag}`, async ({ browser }) => {
      const ctx = await browser.newContext({ viewport: { width: vp.w, height: vp.h } });
      const page = await ctx.newPage();
      const w = H.watch(page);
      const all = {};
      for (const route of H.PUBLIC_ROUTES) {
        await H.openApp(page, route);
        await page.waitForTimeout(500);
        await H.shot(page, `layout-${H.slug(route)}-${tag}`);
        const issues = await checkLayout(page, route, vp);
        if (issues.length) all[route] = issues;
      }
      expect(w.exceptions).toEqual([]);
      expect(all, 'layout issues per route').toEqual({});
      await ctx.close();
    });
  }
});

test.describe('UI-L3 keyboard + scrolling', () => {
  for (const [route, field] of [['/register', 'Password'], ['/register?mode=login', 'Password'], ['/otp', 'Email or phone'], ['/forgot-password', 'Email or phone']]) {
    test(`UI-L3 soft keyboard (viewport 390x520) keeps focused field visible on ${route}`, async ({ browser }) => {
      const ctx = await browser.newContext({ viewport: { width: 390, height: 520 } });
      const page = await ctx.newPage();
      await H.openApp(page, route);
      const input = page.getByRole('textbox', { name: H.HINTS[field], exact: true }).first();
      await input.scrollIntoViewIfNeeded();
      await input.click();
      await page.waitForTimeout(400);
      const box = await input.boundingBox();
      expect(box, 'field has a box').not.toBeNull();
      expect(box.y).toBeGreaterThanOrEqual(0);
      expect(box.y + box.height).toBeLessThanOrEqual(520);
      await H.shot(page, `keyboard-${H.slug(route)}`);
      await ctx.close();
    });
  }

  test('UI-L4 scroll to end: last content is not hidden under the bottom nav (Home, Transactions, Profile, Budget plan)', async ({ browser }) => {
    const auth = await H.signedInContext(browser);
    for (const vp of [{ width: 360, height: 640 }, { width: 390, height: 844 }]) {
      const ctx = await browser.newContext({ storageState: auth.state, viewport: vp });
      const page = await ctx.newPage();
      await H.openApp(page, '/home');
      for (const route of ['/home', '/transactions', '/profile', '/budget-plan']) {
        await H.goHash(page, route);
        await page.mouse.move(vp.width / 2, vp.height / 2);
        for (let i = 0; i < 12; i++) await page.mouse.wheel(0, 1500);
        await page.waitForTimeout(500);
        const boxes = await H.semanticBoxes(page);
        const nav = boxes.filter((b) => b.role === 'button' && ['Home', 'Budget plans', 'Transactions', 'Profile'].includes(b.label));
        const navTop = Math.min(...nav.map((b) => b.y));
        const content = boxes.filter((b) => b.role !== 'button' && b.label && b.bottom > 0 && b.y < navTop + 1 && b.y > 60);
        const lowest = Math.max(...content.map((b) => b.bottom));
        expect(lowest, `${route}@${vp.width}: lowest content bottom vs nav top ${navTop}`).toBeLessThanOrEqual(navTop + 1);
        await H.shot(page, `scrollend-${H.slug(route)}-${vp.width}`);
      }
      await ctx.close();
    }
  });
});
