// M04 Kelola Buku & Kategori (admin) — CRUD buku + upload sampul, kategori (F04).
const path = require('path');
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M04', feature: 'F04', role: 'admin', requirement: 'FR-07' };
const COVER = path.join(__dirname, '..', 'fixtures', 'sample-cover.jpg');
const TITLE = 'Pemrograman Mobile dengan Flutter QA';

async function openBooks(page) {
  await h.login(page, 'admin');
  await h.goTab(page, 'Buku');
  await h.seeText(page, 'Kelola Buku');
}

async function pickCategory(page, name) {
  await page.getByRole('button', { name: /Kategori \*/ }).click();
  await page.waitForTimeout(500);
  await page.getByRole('menuitem', { name }).or(page.getByRole('button', { name, exact: true })).last().click();
  await page.waitForTimeout(400);
}

test.describe('M04 Kelola Buku & Kategori', () => {
  test('TC022 Tambah buku baru beserta sampul tersimpan ke server', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'TAMBAH_BUKU', type: 'Positive', priority: 'P0' });
    await openBooks(page);
    await h.tap(page, 'Tambah Buku');
    await h.chooseFile(page, () => h.tap(page, /Pilih gambar sampul/), COVER);
    await pickCategory(page, 'Teknologi & Pemrograman');
    await h.typeInto(page, 'Judul buku', TITLE);
    await h.typeInto(page, 'Penulis', 'Kelompok 2 UNHASY');
    await h.typeInto(page, 'ISBN', '978-623-00-1234');
    await h.typeInto(page, 'Penerbit', 'UNHASY Press');
    await h.typeInto(page, 'Tahun terbit', '2026');
    await h.typeInto(page, 'Halaman', '240');
    await h.typeInto(page, 'Stok', '4');
    await h.typeInto(page, 'Lokasi rak', 'Rak B-2');
    await evidence.snap('Form tambah buku terisi lengkap dengan pratinjau sampul');
    await h.tap(page, 'Simpan Buku');
    await h.seeText(page, 'Buku baru berhasil ditambahkan.');
    await h.typeInto(page, 'Cari judul', 'Flutter QA');
    await page.waitForTimeout(1500);
    await expect(h.card(page, new RegExp('^' + TITLE))).toBeVisible();
    await evidence.snap('Buku baru tampil di daftar Kelola Buku');
    if (h.dbAvailable()) {
      const row = h.dbScalar(`select concat(stock,'|',available_stock,'|',cover_image is not null) from items where title='${TITLE}'`);
      expect(row).toBe('4|4|1');
    }
  });

  test('TC023 Tambah buku dengan field wajib kosong ditolak', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'TAMBAH_BUKU', type: 'Negative', priority: 'P1' });
    await openBooks(page);
    await h.tap(page, 'Tambah Buku');
    await h.typeInto(page, 'Stok', '');
    await h.tap(page, 'Simpan Buku');
    for (const msg of ['Kategori wajib dipilih.', 'Judul wajib diisi.', 'Penulis wajib diisi.', 'Stok wajib diisi.']) {
      await h.seeText(page, msg);
    }
    await evidence.snap('Validasi field wajib pada form buku');
  });

  test('TC024 Batas nilai: tahun terbit 1899 & tahun depan, stok negatif ditolak', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'TAMBAH_BUKU', type: 'Boundary', priority: 'P2' });
    const nextYear = new Date().getFullYear() + 1;
    await openBooks(page);
    await h.tap(page, 'Tambah Buku');
    await h.typeInto(page, 'Tahun terbit', '1899');
    await h.typeInto(page, 'Stok', '-1');
    await h.tap(page, 'Simpan Buku');
    await h.seeText(page, `Tahun terbit harus antara 1900 dan ${nextYear - 1}.`);
    await h.seeText(page, 'Stok harus antara 0 dan 9999.');
    await evidence.snap('Tahun 1899 dan stok -1 ditolak');
    await h.typeInto(page, 'Tahun terbit', String(nextYear));
    await h.tap(page, 'Simpan Buku');
    await h.seeText(page, `Tahun terbit harus antara 1900 dan ${nextYear - 1}.`);
    await h.typeInto(page, 'Tahun terbit', '1900');
    await h.typeInto(page, 'Stok', '0');
    await h.tap(page, 'Simpan Buku');
    await h.notSeeText(page, 'Tahun terbit harus antara');
    await h.notSeeText(page, 'Stok harus antara');
    await evidence.snap(`Tahun ${nextYear} ditolak; nilai batas 1900 dan stok 0 diterima`);
  });

  test('TC025 Ubah data buku tersimpan dan tampil di detail', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'UBAH_BUKU', type: 'Positive', priority: 'P1' });
    await openBooks(page);
    await h.typeInto(page, 'Cari judul', 'Flutter QA');
    await page.waitForTimeout(1500);
    await h.openCard(page, new RegExp('^' + TITLE));
    await h.tap(page, 'Edit buku');
    await h.typeInto(page, 'Stok', '6');
    await h.typeInto(page, 'Lokasi rak', 'Rak C-1');
    await evidence.snap('Form ubah buku: stok 6, rak C-1');
    await h.tap(page, 'Simpan Perubahan');
    await h.seeText(page, 'Data buku berhasil diperbarui.');
    await h.seeText(page, 'Rak C-1');
    await h.seeText(page, 'Tersedia 6 dari 6 eksemplar');
    await evidence.snap('Detail buku menampilkan data terbaru');
  });

  test('TC026 Hapus buku menghilangkannya dari katalog', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'HAPUS_BUKU', type: 'Positive', priority: 'P1' });
    await openBooks(page);
    await h.typeInto(page, 'Cari judul', 'Flutter QA');
    await page.waitForTimeout(1500);
    await h.openCard(page, new RegExp('^' + TITLE));
    await h.tap(page, 'Hapus buku');
    await evidence.snap('Konfirmasi hapus buku');
    await h.dialogTap(page, 'Hapus');
    await h.seeText(page, 'Buku berhasil dihapus.');
    await page.waitForTimeout(1500);
    await h.seeText(page, 'Buku tidak ditemukan');
    await evidence.snap('Buku sudah tidak ada di daftar');
    if (h.dbAvailable()) {
      expect(h.dbScalar(`select deleted_at is not null from items where title='${TITLE}'`)).toBe('1');
    }
  });

  test('TC027 Buku yang sedang diajukan anggota tidak dapat dihapus', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'HAPUS_BUKU', type: 'Negative', priority: 'P1' });
    await openBooks(page);
    await h.typeInto(page, 'Cari judul', 'Negeri 5 Menara'); // ada di pengajuan pending seeder
    await page.waitForTimeout(1500);
    await h.openCard(page, /^Negeri 5 Menara/);
    await h.tap(page, 'Hapus buku');
    await h.dialogTap(page, 'Hapus');
    await h.seeText(page, 'Buku tidak dapat dihapus karena sedang dipinjam atau diajukan anggota.');
    await evidence.snap('Penghapusan ditolak server (409) dan pesan tampil');
  });

  test('TC028 Kelola kategori: tambah, nama duplikat, ubah, hapus', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'KATEGORI', requirement: 'FR-04', type: 'Workflow', priority: 'P1' });
    await openBooks(page);
    await h.tap(page, 'Kelola kategori');
    await h.tap(page, 'Tambah Kategori');
    await h.typeInto(page, 'Nama kategori', 'Novel');
    await h.dialogTap(page, 'Simpan');
    await h.seeText(page, /name.*(sudah|digunakan|taken)|Nama.*sudah/i);
    await evidence.snap('Nama kategori duplikat ditolak');
    await h.typeInto(page, 'Nama kategori', 'Komik QA');
    await h.typeInto(page, 'Deskripsi', 'Kategori uji QA');
    await h.dialogTap(page, 'Simpan');
    await h.seeText(page, 'Kategori "Komik QA" ditambahkan.');
    await expect(h.card(page, /^Komik QA/)).toBeVisible();
    await evidence.snap('Kategori baru tampil di daftar');
    await h.tap(page, 'Ubah Komik QA');
    await h.typeInto(page, 'Nama kategori', 'Komik & Manga QA');
    await h.dialogTap(page, 'Simpan');
    await h.seeText(page, 'Kategori diperbarui.');
    await h.tap(page, 'Hapus Komik & Manga QA');
    await h.dialogTap(page, 'Hapus');
    await h.seeText(page, 'Kategori dihapus.');
    await h.notSeeText(page, 'Komik & Manga QA');
    await h.tap(page, 'Hapus Novel');
    await h.dialogTap(page, 'Hapus');
    await h.seeText(page, 'Kategori tidak dapat dihapus karena masih memiliki data buku.');
    await evidence.snap('Kategori berisi buku tidak dapat dihapus');
  });
});
