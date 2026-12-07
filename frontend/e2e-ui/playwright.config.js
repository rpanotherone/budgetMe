// Playwright config for the Spenticals UI specs. Expects the release web build on UI_BASE_URL (default :8099)
// and a backend on UI_API_URL (default :8089); see README.md.
const { defineConfig, devices } = require('@playwright/test');

// the app follows the OS theme (System default); the dark baseline is the reference for pixel/contrast checks
const desktop = { viewport: { width: 1280, height: 800 }, colorScheme: 'dark' };

module.exports = defineConfig({
  testDir: './specs',
  timeout: 120000,
  expect: { timeout: 10000 },
  fullyParallel: false,
  workers: 2,
  retries: 0,
  reporter: [['list'], ['json']],
  use: { ...desktop, trace: 'off', video: 'off', screenshot: 'off', actionTimeout: 15000 },
  projects: [
    { name: 'chromium', use: { ...devices['Desktop Chrome'], ...desktop } },
    { name: 'chrome', use: { ...devices['Desktop Chrome'], ...desktop, channel: 'chrome' } },
    { name: 'msedge', use: { ...devices['Desktop Edge'], ...desktop, channel: 'msedge' } },
    { name: 'firefox', use: { ...devices['Desktop Firefox'], ...desktop } },
    { name: 'webkit', use: { ...devices['Desktop Safari'], ...desktop } },
  ],
});
