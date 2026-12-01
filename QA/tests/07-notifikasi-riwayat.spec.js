// M07 Notifikasi & Riwayat (F09).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M07', feature: 'F09', requirement: 'FR-12' };

test.describe('M07 Notifikasi & Riwayat', () => {
  test('TC041 Badge notifikasi sama dengan jumlah belum dibaca di server', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'NOTIFIKASI', role: 'user3', type: 'Integration', priority: 'P1' });
    const token = await h.apiToken('user3');
    const { json } = await h.api('GET', '/notifications/unread-count', { token });
    expect(json.data.unread).toBeGreaterThan(0);
    await h.login(page, 'user3');
    await expect(page.getByRole('button', { name: new RegExp(`^Notifikasi\\s*${json.data.unread}$`) }).first()).toBeVisible();
    await evidence.snap(`Badge lonceng menampilkan ${json.data.unread} notifikasi belum dibaca`);
  });

  test('TC042 Notifikasi status peminjaman dapat dibuka ke detail transaksi', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'NOTIFIKASI', role: 'user3', type: 'Workflow', priority: 'P1' });
    await h.login(page, 'user3');
    await h.tap(page, /^Notifikasi/);
    await h.seeText(page, 'Peminjaman disetujui');
    await h.seeText(page, 'Pengembalian selesai');
    await evidence.snap('Daftar notifikasi: disetujui, diambil, pengembalian (dari alur M06)');
    await h.openCard(page, /^Peminjaman disetujui/);
    await h.seeText(page, 'Detail Peminjaman');
    await h.seeText(page, 'Dikembalikan');
    await evidence.snap('Notifikasi membuka detail transaksi terkait');
  });

  test('TC043 Tandai semua dibaca menghilangkan badge', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'NOTIFIKASI', role: 'user3', type: 'Positive', priority: 'P2' });
    await h.login(page, 'user3');
    await h.tap(page, /^Notifikasi/);
    await h.tap(page, 'Tandai semua');
    await h.seeText(page, 'Semua notifikasi ditandai sudah dibaca.');
    await h.back(page);
    await expect(page.getByRole('button', { name: 'Notifikasi', exact: true }).first()).toBeVisible();
    await evidence.snap('Badge notifikasi hilang setelah semua dibaca');
    const token = await h.apiToken('user3');
    expect((await h.api('GET', '/notifications/unread-count', { token })).json.data.unread).toBe(0);
  });

  test('TC044 Riwayat hanya berisi transaksi selesai dan bisa difilter', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'RIWAYAT', role: 'admin', type: 'Positive', priority: 'P2' });
    await h.login(page, 'admin');
    await h.goTab(page, 'Transaksi');
    await h.tap(page, 'Riwayat');
    await h.seeText(page, 'Riwayat Peminjaman');
    await expect(h.card(page, /^BR-\d{8}-\d{4}/)).toBeVisible();
    await expect(page.getByRole('button', { name: /^BR-.*(Menunggu|Disetujui|Dipinjam)/ })).toHaveCount(0);
    await evidence.snap('Riwayat berisi transaksi Dikembalikan/Ditolak/Dibatalkan');
    await h.chip(page, 'Ditolak');
    await expect(page.getByRole('button', { name: /^BR-.*Ditolak/ }).first()).toBeVisible();
    await expect(page.getByRole('button', { name: /^BR-.*Dikembalikan/ })).toHaveCount(0);
    await evidence.snap('Filter riwayat: Ditolak');
  });
});
