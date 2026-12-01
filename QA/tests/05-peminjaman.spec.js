// M05 Pengajuan Peminjaman (anggota) — daftar pinjam, kuota, pembatalan, hak akses (F06).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M05', feature: 'F06', requirement: 'FR-08' };

async function addToCart(page, title) {
  await h.typeInto(page, 'Cari judul', title);
  await page.waitForTimeout(1500);
  await h.card(page, new RegExp('^' + title)).getByRole('button', { name: 'Tambah ke daftar pinjam' }).click();
  await page.waitForTimeout(500);
}

test.describe('M05 Pengajuan Peminjaman', () => {
  test('TC029 Anggota mengajukan peminjaman dan admin mendapat notifikasi', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'PENGAJUAN', role: 'user3', type: 'Positive', priority: 'P0' });
    await h.login(page, 'user3');
    await h.goTab(page, 'Katalog');
    await addToCart(page, 'Sapiens');
    await h.seeText(page, '"Sapiens" ditambahkan ke daftar pinjam.');
    await h.tap(page, /Daftar Pinjam/);
    await h.typeInto(page, 'Catatan untuk admin', 'Untuk tugas sejarah');
    await evidence.snap('Daftar Pinjam berisi Sapiens + catatan');
    await h.tap(page, /Ajukan Peminjaman/);
    await h.dialogTap(page, 'Ajukan');
    await h.seeText(page, 'Pengajuan peminjaman berhasil dikirim.');
    await h.seeText(page, 'Detail Peminjaman');
    await h.seeText(page, 'Menunggu');
    await h.seeText(page, 'Untuk tugas sejarah');
    await evidence.snap('Pengajuan tersimpan dengan status Menunggu');
    if (h.dbAvailable()) {
      const code = h.dbScalar("select code from transactions where user_id=(select id from users where email='budi@bookrent.test') and status='pending' order by id desc limit 1");
      expect(code).toMatch(/^BR-\d{8}-\d{4}$/);
      expect(Number(h.dbScalar(`select count(*) from notifications where type='loan_request' and message like '%${code}%'`))).toBeGreaterThan(0);
    }
  });

  test('TC030 Daftar pinjam dibatasi maksimal 3 buku per pengajuan', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'KUOTA', role: 'user3', type: 'Boundary', priority: 'P1' });
    await h.login(page, 'user3');
    await h.goTab(page, 'Katalog');
    for (const t of ['Laskar Pelangi', 'Bumi Manusia', 'Cantik Itu Luka']) await addToCart(page, t);
    await expect(page.getByRole('button', { name: /Daftar Pinjam/ })).toContainText('3');
    await addToCart(page, 'Clean Code');
    await h.seeText(page, 'Maksimal 3 buku per pengajuan.');
    await evidence.snap('Buku ke-4 ditolak: maksimal 3 buku');
  });

  test('TC031 Server menolak pengajuan yang melebihi kuota buku aktif', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'KUOTA', role: 'user', type: 'Negative', priority: 'P1' });
    // anggota@ sudah memiliki 2 buku pada pengajuan pending (data seeder) → sisa kuota 1
    await h.login(page, 'user');
    await h.goTab(page, 'Katalog');
    await addToCart(page, 'Laskar Pelangi');
    await addToCart(page, 'Cantik Itu Luka');
    await h.tap(page, /Daftar Pinjam/);
    await h.tap(page, /Ajukan Peminjaman/);
    await h.dialogTap(page, 'Ajukan');
    await h.seeText(page, 'Kuota peminjaman maksimal 3 buku. Saat ini Anda memiliki 2 buku aktif.');
    await evidence.snap('Pesan kuota dari server tampil, pengajuan tidak dibuat');
  });

  test('TC032 Buku dengan stok habis tidak dapat dipinjam', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'STOK', role: 'user', type: 'Negative', priority: 'P2' });
    await h.login(page, 'user');
    await h.goTab(page, 'Katalog');
    await h.typeInto(page, 'Cari judul', 'Filosofi');
    await page.waitForTimeout(1500);
    await expect(h.card(page, /^Filosofi Teras/).getByRole('button', { name: 'Tambah ke daftar pinjam' })).toBeDisabled();
    await h.openCard(page, /^Filosofi Teras/);
    await expect(page.getByRole('button', { name: /Stok habis/ })).toBeDisabled();
    await evidence.snap('Tombol pinjam nonaktif untuk buku stok 0');
  });

  test('TC033 Anggota membatalkan pengajuan yang masih menunggu', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'PEMBATALAN', role: 'user', type: 'Workflow', priority: 'P1' });
    await h.login(page, 'user');
    await h.goTab(page, 'Pinjaman');
    await h.chip(page, 'Menunggu');
    await h.openCard(page, /^BR-\d{8}-\d{4}/);
    await h.tap(page, 'Batalkan Pengajuan');
    await h.dialogTap(page, 'Batalkan');
    await h.seeText(page, 'Pengajuan dibatalkan.');
    await h.seeText(page, 'Dibatalkan');
    await expect(page.getByRole('button', { name: 'Batalkan Pengajuan' })).toHaveCount(0);
    await evidence.snap('Status berubah menjadi Dibatalkan, tombol batal hilang');
  });

  test('TC034 Hak akses: anggota tidak memiliki menu & aksi admin', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'HAK_AKSES', role: 'user', requirement: 'NFR-02', type: 'Access Control', priority: 'P0' });
    await h.login(page, 'user');
    await expect(page.getByRole('tab', { name: 'Transaksi' })).toHaveCount(0);
    await h.goTab(page, 'Katalog');
    await expect(page.getByRole('button', { name: 'Tambah Buku' })).toHaveCount(0);
    await h.openCard(page, /^Laskar Pelangi/);
    await expect(page.getByRole('button', { name: 'Hapus buku' })).toHaveCount(0);
    await expect(page.getByRole('button', { name: 'Edit buku' })).toHaveCount(0);
    await evidence.snap('Detail buku versi anggota tanpa tombol edit/hapus');
    // backend tetap menolak walau anggota memanggil API admin secara langsung
    const token = await h.apiToken('user');
    const res = await h.api('POST', '/books', { token, body: { title: 'x', author: 'y', category_id: 1, stock: 1 } });
    expect(res.status).toBe(403);
  });
});
