// @ts-check
const { defineConfig } = require('@playwright/test');

const WEB_PORT = process.env.E2E_WEB_PORT || '8098';
const channel = process.env.E2E_BROWSER_CHANNEL === undefined ? 'chrome' : process.env.E2E_BROWSER_CHANNEL;

module.exports = defineConfig({
  testDir: './specs',
  timeout: 90_000,
  expect: { timeout: 15_000 },
  workers: 1, // one backend with shared in-memory stores: keep runs deterministic
  retries: 0,
  reporter: [['list']],
  use: {
    baseURL: `http://localhost:${WEB_PORT}`,
    viewport: { width: 390, height: 844 },
    ...(channel ? { channel } : {}),
    trace: 'retain-on-failure',
  },
  webServer: {
    command: 'node serve.js',
    url: `http://localhost:${WEB_PORT}/index.html`,
    reuseExistingServer: true,
    timeout: 30_000,
    env: { E2E_WEB_PORT: WEB_PORT },
  },
});
