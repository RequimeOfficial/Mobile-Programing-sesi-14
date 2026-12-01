// TC000 — Validasi environment sebelum pengujian (skill: Phase 1 Environment Validation).
const { test, expect } = require('../lib/fixtures');
const { API_URL, openApp, button } = require('./helpers');
const { BASE_URL } = require('../lib/env');

test('TC000 Environment: frontend Flutter & backend API dapat diakses', async ({ page, tc, evidence }) => {
  tc({ module: 'M00', feature: 'ENV', featureName: 'ENVIRONMENT', role: 'public', type: 'Environment', priority: 'P0' });

  const api = await fetch(API_URL + '/');
  expect(api.status, `API ${API_URL} harus merespons`).toBe(200);
  expect((await api.json()).data.app).toBe('BookRent');

  const res = await page.goto(BASE_URL);
  expect(res.status()).toBe(200);
  await openApp(page);
  await expect(button(page, 'Masuk', true)).toBeVisible({ timeout: 20_000 });
  await evidence.snap('Halaman awal aplikasi BookRent (login) berhasil dimuat');
  expect(evidence.consoleErrors, 'tidak ada error JavaScript saat memuat aplikasi').toEqual([]);
});
