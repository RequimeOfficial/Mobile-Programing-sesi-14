// M09 Tampilan & Penanganan Error — ukuran layar, koneksi gagal, sesi kedaluwarsa, aksesibilitas.
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M09', feature: 'NFR', requirement: 'NFR-01' };

test.describe('M09 Tampilan & Penanganan Error', () => {
  test('TC050 Tampilan ponsel kecil 360×740 tetap utuh', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'RESPONSIF', role: 'user', type: 'UI', priority: 'P2' });
    await page.setViewportSize({ width: 360, height: 740 });
    await h.login(page, 'user');
    await h.seeText(page, 'Sisa kuota');
    await evidence.snap('Beranda pada layar 360×740');
    await h.goTab(page, 'Katalog');
    await evidence.snap('Katalog pada layar 360×740');
    await h.goTab(page, 'Profil');
    await evidence.snap('Profil pada layar 360×740');
    expect(evidence.consoleErrors).toEqual([]);
  });

  test('TC051 Tampilan tablet 768×1024 tetap utuh', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'RESPONSIF', role: 'admin', type: 'UI', priority: 'P3' });
    await page.setViewportSize({ width: 768, height: 1024 });
    await h.login(page, 'admin');
    await h.seeText(page, 'Buku Terpopuler');
    await evidence.snap('Dashboard admin pada layar tablet');
  });

  test('TC052 Server API tidak dapat dihubungi menampilkan pesan yang jelas', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'ERROR_KONEKSI', role: 'public', type: 'Error Handling', priority: 'P1' });
    await page.route('**/api/**', (route) => route.abort('connectionrefused'));
    await h.loginWith(page, 'anggota@bookrent.test', 'apa-saja-123');
    await h.seeText(page, 'Tidak dapat terhubung ke server BookRent. Pastikan server API berjalan.');
    await evidence.snap('Pesan koneksi gagal saat API mati');
  });

  test('TC053 Token dicabut di server → aplikasi kembali ke login', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'SESI', role: 'user', requirement: 'NFR-02', type: 'Security', priority: 'P1' });
    await h.login(page, 'user');
    const token = await page.evaluate(() => localStorage.getItem('flutter.bookrent_token'));
    expect(token).toBeTruthy();
    await h.api('POST', '/logout', { token: JSON.parse(token) });
    // buka notifikasi → memicu request baru dengan token yang sudah tidak berlaku
    await page.getByRole('button', { name: /^Notifikasi/ }).first().click({ timeout: 5_000 }).catch(() => {});
    await expect(h.button(page, 'Masuk', true)).toBeVisible({ timeout: 15_000 });
    await h.seeText(page, 'Sesi berakhir. Silakan login kembali.');
    await evidence.snap('Token tidak berlaku → otomatis ke halaman login');
  });

  test('TC054 Label aksesibilitas kartu buku tidak terbaca ganda', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'AKSESIBILITAS', role: 'user', requirement: 'NFR-03', type: 'UI', priority: 'P3' });
    await h.login(page, 'user');
    await h.goTab(page, 'Katalog');
    await expect(h.card(page, /Laskar Pelangi/)).toBeVisible();
    await evidence.snap('Kartu buku pada katalog (diperiksa lewat pohon semantics / pembaca layar)');
    // baris pertama snapshot aksesibilitas = label yang dibacakan pembaca layar
    const label = (await h.card(page, /Laskar Pelangi/).ariaSnapshot()).split('\n')[0];
    const occurrences = (label.match(/Laskar Pelangi/g) || []).length;
    expect(occurrences, `label kartu: ${label}`).toBe(1);
  });
});
