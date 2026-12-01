// @ts-check
const { defineConfig, devices } = require('@playwright/test');
const { BASE_URL, VIEWPORT, WS_ENDPOINT } = require('./lib/env');

module.exports = defineConfig({
  testDir: './tests',
  globalSetup: require.resolve('./lib/global-setup.js'),
  outputDir: './results/artifacts',
  fullyParallel: false, // berurutan: alur bisnis saling bergantung & bukti mudah ditelusuri
  workers: 1,
  retries: 0, // QA: jangan menyembunyikan kegagalan dengan retry otomatis
  timeout: 60_000,
  expect: { timeout: 10_000 },
  reporter: [
    ['list'],
    ['json', { outputFile: 'results/test-results.json' }],
    ['html', { outputFolder: 'results/html', open: 'never' }],
  ],
  use: {
    baseURL: BASE_URL,
    locale: 'id-ID',
    timezoneId: 'Asia/Jakarta',
    trace: 'retain-on-failure',
    screenshot: 'off', // screenshot bukti diambil oleh fixture `evidence`
    ...(WS_ENDPOINT ? { connectOptions: { wsEndpoint: WS_ENDPOINT } } : {}),
  },
  projects: [
    {
      // Aplikasi mobile → diuji pada ukuran layar ponsel (Pixel 7, 412×915)
      name: 'mobile-chromium',
      use: { ...devices['Pixel 7'], viewport: VIEWPORT, deviceScaleFactor: 2, isMobile: false, hasTouch: false },
    },
  ],
});
