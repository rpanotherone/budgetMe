// Shared helpers for the BudgetMe Flutter-web UI specs.
const fs = require('fs');
const path = require('path');

const BASE = process.env.UI_BASE_URL || 'http://localhost:8099';
const API = process.env.UI_API_URL || 'http://localhost:8089';
const SHOT_DIR = process.env.UI_SHOT_DIR || path.join(__dirname, 'test-results', 'shots');
fs.mkdirSync(SHOT_DIR, { recursive: true });

// Every authenticated screen (router.dart). The splash is transient and not listed.
const AUTH_ROUTES = [
  '/home', '/budget-plan', '/add-expense', '/transactions', '/sync-status', '/notifications',
  '/investments', '/loans', '/groups', '/categories', '/reports', '/export', '/icon-manager', '/profile',
];
const PUBLIC_ROUTES = ['/', '/register', '/register?mode=login', '/otp', '/forgot-password'];
const WIDTHS = [320, 360, 390, 430, 600, 768, 1024, 1440];

let counter = 0;
function unique(prefix = 'ui') {
  counter += 1;
  return `${prefix}${Date.now().toString(36)}${process.pid}${counter}`;
}
function uniqueUser() {
  const id = unique('u');
  // 10 digit phone derived from the clock so parallel runs do not collide
  const phone = String(6000000000 + Math.floor(Math.random() * 3999999999)).slice(0, 10);
  return { name: `UI Tester ${id}`, email: `${id}@example.com`, phone, password: 'Passw0rd!UiTest' };
}

/** Collects console errors, uncaught exceptions and failed/4xx-5xx network calls. */
function watch(page) {
  const w = { errors: [], warnings: [], exceptions: [], failed: [], http: [], all: [] };
  page.on('console', (m) => {
    const t = m.text();
    w.all.push(`${m.type()}: ${t}`);
    if (m.type() === 'error') w.errors.push(t);
    if (m.type() === 'warning') w.warnings.push(t);
    if (/EXCEPTION CAUGHT BY|RenderFlex overflowed|Unhandled Exception/i.test(t)) w.exceptions.push(t);
  });
  page.on('pageerror', (e) => w.exceptions.push(`pageerror: ${e.message}`));
  page.on('requestfailed', (r) => w.failed.push(`${r.method()} ${r.url()} ${r.failure() && r.failure().errorText}`));
  page.on('response', (r) => {
    if (r.status() >= 400) w.http.push(`${r.status()} ${r.request().method()} ${r.url()}`);
  });
  return w;
}

/** Click Flutter's hidden "Enable accessibility" placeholder so the semantics (DOM) tree exists. */
async function enableSemantics(page) {
  await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 45000 });
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await page.waitForSelector('flt-semantics', { state: 'attached', timeout: 15000 });
}

async function openApp(page, hash = '') {
  // cache-busting query forces a fresh document (a hash-only change would not recreate the semantics placeholder)
  await page.goto(`${BASE}/?_=${Date.now()}${hash ? "#" + hash : ""}`);
  await enableSemantics(page);
  await page.waitForTimeout(600);
}

/** Navigates inside the running app by hash (no reload). */
async function goHash(page, route) {
  await page.evaluate((r) => { window.location.hash = r; }, route);
  await page.waitForTimeout(700);
}

async function currentHash(page) {
  return page.evaluate(() => window.location.hash);
}

/** Registers a brand-new user through the real UI and returns the user. Leaves the page on /home. */
async function uiRegister(page, user = uniqueUser()) {
  await openApp(page);
  await page.getByRole('button', { name: 'Skip' }).click();
  await page.waitForTimeout(500);
  await fillField(page, 'Full name', user.name);
  await fillField(page, 'Email address', user.email);
  await fillField(page, 'Phone number', user.phone);
  await fillField(page, 'Password', user.password);
  await page.getByRole('button', { name: 'Create Account' }).click();
  await page.waitForFunction(() => location.hash.startsWith('#/home'), null, { timeout: 20000 });
  await page.waitForTimeout(500);
  return user;
}

// Each BmTextField renders two <input>s: a disabled one named by the visible label and the real, enabled one whose
// accessible name is the hint text (see UI-A1 in docs/UI_TEST_REPORT.md). Playwright can only type into the latter.
const HINTS = {
  'Full name': 'Your full name', 'Email address': 'you@example.com', 'Email or phone': 'you@example.com',
  'Phone number': '9876543210', Password: '••••••••', OTP: '123456',
};
async function fillField(page, label, value) {
  const f = page.getByRole('textbox', { name: HINTS[label] || label, exact: true }).first();
  await f.click();
  await page.keyboard.press('Control+A');
  await page.keyboard.insertText(value);
}

/** Creates a context that is already signed in (registers once; storage state is reusable within the TTL). */
async function signedInContext(browser, options = {}) {
  const ctx = await browser.newContext(options);
  const page = await ctx.newPage();
  const user = await uiRegister(page);
  const state = await ctx.storageState();
  await ctx.close();
  return { state, user };
}

/** Bounding boxes of the semantics elements (role/label) currently in the DOM, in CSS px. */
async function semanticBoxes(page) {
  return page.evaluate(() => {
    const out = [];
    document.querySelectorAll('flt-semantics').forEach((e) => {
      const r = e.getBoundingClientRect();
      if (r.width === 0 && r.height === 0) return;
      out.push({
        role: e.getAttribute('role') || '',
        label: (e.getAttribute('aria-label') || e.textContent || '').trim().slice(0, 60),
        disabled: e.getAttribute('aria-disabled') === 'true',
        tag: e.tagName,
        x: r.x, y: r.y, w: r.width, h: r.height, right: r.right, bottom: r.bottom,
        clickable: e.hasAttribute('flt-tappable') || ['button', 'link', 'checkbox', 'switch', 'tab', 'menuitem'].includes(e.getAttribute('role') || ''),
      });
    });
    return out;
  });
}

async function shot(page, name) {
  const file = path.join(SHOT_DIR, `${name}.png`);
  await page.screenshot({ path: file });
  return file;
}

function slug(route) {
  return route === '/' ? 'onboarding' : route.replace(/^\//, '').replace(/[^a-z0-9]+/gi, '-');
}

// Production bugs found by these specs. A spec listed here is marked fixme (skipped, never weakened) with the bug id;
// delete the entry when the bug is fixed so the spec runs again. Details: docs/UI_TEST_REPORT.md, BUG_TRACKER.md section B.
const KNOWN = {
  'UI-A1': 'FE-047/FE-055: axe serious violations (unlabeled back/close, export switches, logo img without alt)',
  'UI-A2': 'FE-047: controls without accessible name (add-expense close, budget-plan back, export switches)',
  'UI-A3': 'FE-046: touch targets below 44 px (bottom nav, text buttons 32 px)',
  'UI-A4': 'FE-053: every text field renders two inputs (disabled label input + hint-named input)',
  'UI-A5': 'FE-054: error banner is not a live region / alert',
  'UI-A6': 'FE-053: autocomplete tokens missing (name/tel/password inputs use off)',
  'UI-A8': 'FE-056: Enter does not submit the login form',
  'UI-N5': 'FE-042: Groups has no bottom nav',
  'UI-N8': 'FE-013: Transactions + button does nothing',
  'UI-N9': 'FE-042: dead-end screens',
  'UI-N10': 'FE-042: feature screens have no inbound link',
  'UI-N11': 'FE-018/FE-019: dead controls (See all, Continue to Review, Save Expense, Send reminders, Generate Export)',
  'UI-F4': 'FE-048: no client-side email validation',
  'UI-F5': 'FE-057: no phone validation feedback',
  'UI-F7': 'FE-052: double click sends two register requests',
};
function known(test, id) {
  if (KNOWN[id]) test.fixme(true, 'Known bug ' + KNOWN[id]);
}

module.exports = {
  KNOWN, known,
  BASE, API, SHOT_DIR, AUTH_ROUTES, PUBLIC_ROUTES, WIDTHS,
  HINTS, unique, uniqueUser, watch, enableSemantics, openApp, goHash, currentHash, uiRegister, fillField,
  signedInContext, semanticBoxes, shot, slug,
};
