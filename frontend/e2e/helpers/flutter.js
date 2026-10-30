// Helpers for driving the Flutter web app (CanvasKit + semantics tree) with Playwright.
const { expect, request } = require('@playwright/test');

const API = process.env.E2E_API_URL || 'http://localhost:8088/api/v1';
const PASSWORD = 'Passw0rd!xyz';

/** Unique credentials per call, so specs are independent of each other and of earlier runs. */
function uniqueUser(tag = 'e2e') {
  const n = `${Date.now()}${Math.floor(Math.random() * 1000)}`;
  return { email: `${tag}${n}@example.com`, phone: `9${n.slice(-9)}`, name: 'E2E Tester', password: PASSWORD };
}

/** Creates the account through the API (fast, no UI). Returns the token pair issued at registration. */
async function apiRegister(user) {
  const ctx = await request.newContext();
  const res = await ctx.post(`${API}/auth/register`, {
    data: { email: user.email, phone: user.phone, fullName: user.name, password: user.password },
  });
  expect(res.status(), await res.text()).toBe(201);
  const body = await res.json();
  await ctx.dispose();
  return body.data;
}

async function apiPost(path, data) {
  const ctx = await request.newContext();
  const res = await ctx.post(`${API}${path}`, { data });
  const out = { status: res.status(), body: await res.json().catch(() => null) };
  await ctx.dispose();
  return out;
}

/** Records console output and page errors for the "no secrets in the console" checks. */
function collectConsole(page) {
  const lines = [];
  page.on('console', (m) => lines.push(m.text()));
  page.on('pageerror', (e) => lines.push(`PAGEERROR ${e.message}`));
  return lines;
}

/** Flutter only builds the DOM semantics tree after the (invisible) placeholder is activated. */
async function enableSemantics(page) {
  await page.waitForSelector('flt-semantics-placeholder, flt-semantics', { state: 'attached' });
  await page.evaluate(() => {
    const p = document.querySelector('flt-semantics-placeholder');
    if (p) p.click();
  });
  await page.waitForSelector('flt-semantics', { state: 'attached' });
}

/** Navigates to a hash route (the web build uses hash URLs) and enables semantics. */
async function openApp(page, route = '') {
  await page.goto(route ? `/#/${route.replace(/^#?\/?/, '')}` : '/');
  // a hash-only change does not reload the page: force a fresh boot so every open behaves like a reload/deep link
  await page.reload();
  await enableSemantics(page);
}

function button(page, name, exact = false) {
  return page.getByRole('button', { name, exact });
}

function field(page, name) {
  return page.getByRole('textbox', { name, exact: true });
}

/**
 * Types into a Flutter text field. The semantics <input> cannot be filled directly: click the field's rectangle (this
 * focuses the real editable), select-all and type with the keyboard.
 */
async function fillField(page, name, value) {
  const loc = field(page, name);
  await expect(loc).toHaveCount(1);
  const box = await loc.evaluate((e) => {
    const r = e.parentElement.getBoundingClientRect();
    return [r.x + r.width / 2, r.y + r.height / 2];
  });
  await page.mouse.click(box[0], box[1]);
  await page.keyboard.press('Control+A');
  await page.keyboard.type(value, { delay: 4 });
}

/** All text currently exposed through the semantics host (visible text plus aria-labels, e.g. live-region banners). */
async function screenText(page) {
  return page.evaluate(() => {
    const h = document.querySelector('flt-semantics-host');
    if (!h) return '';
    const labels = [...h.querySelectorAll('[aria-label]')].map((e) => e.getAttribute('aria-label'));
    return (h.innerText + ' ' + labels.join(' ')).replace(/\s+/g, ' ');
  });
}

/** True when the page shows an application document (not about:blank after stepping past the first history entry). */
function onApp(page) {
  return /^https?:\/\//.test(page.url());
}

async function storageDump(page) {
  return page.evaluate(() => ({ ...localStorage }));
}

const SECRET_KEY = /access|refresh|token|user_id|expiry/i;

/** Storage keys that hold session material (everything except the onboarding flag). */
async function sessionKeys(page) {
  return Object.keys(await storageDump(page)).filter((k) => SECRET_KEY.test(k));
}

function logInButton(page) {
  return page.getByRole('button', { name: 'Log In', exact: true });
}

/** First launch -> skip onboarding (when shown) -> arrive at the register page. */
async function toAuthPage(page) {
  await openApp(page, '');
  const skip = button(page, 'Skip');
  await expect(skip.or(button(page, 'Create Account')).first()).toBeVisible();
  if (await skip.count()) {
    await skip.click();
  }
  await expect(button(page, 'Create Account')).toBeVisible();
}

/** Opens the login form (from the register page). */
async function toLoginForm(page) {
  const toggle = button(page, 'Already have an account');
  if (await toggle.count()) {
    await toggle.click();
  }
  await expect(logInButton(page)).toBeVisible();
}

async function submitLogin(page, username, password) {
  await fillField(page, 'Email or phone', username);
  await fillField(page, 'Password', password);
  await logInButton(page).click();
}

/** Full UI login of an existing account; resolves when Home is shown. */
async function uiLogin(page, user) {
  await toAuthPage(page);
  await toLoginForm(page);
  await submitLogin(page, user.email, user.password);
  await expect(page).toHaveURL(/#\/home/);
}

async function uiLogout(page) {
  await button(page, 'Profile').first().click();
  const out = button(page, 'Sign Out');
  await expect(out).toBeVisible();
  await out.click();
  await expect(page).not.toHaveURL(/#\/(home|profile)/);
}

module.exports = {
  API, PASSWORD, uniqueUser, apiRegister, apiPost, collectConsole, enableSemantics, openApp, button, field,
  fillField, screenText, storageDump, sessionKeys, logInButton, onApp, toAuthPage, toLoginForm, submitLogin, uiLogin, uiLogout,
};
