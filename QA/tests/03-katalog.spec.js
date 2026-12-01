// M03 Katalog — daftar buku, pencarian, filter, urutan, detail (F03, F05).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M03', role: 'user' };

async function openCatalog(page) {
  await h.login(page, 'user');
  await h.goTab(page, 'Katalog');
  await h.seeText(page, 'Katalog Buku');
}

async function search(page, text) {
  await h.typeInto(page, 'Cari judul', text);
  await page.waitForTimeout(1500); // debounce 500 ms + respons API
}

test.describe('M03 Katalog & Pencarian', () => {
  test('TC014 Katalog menampilkan daftar buku lengkap dengan stok', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F03', featureName: 'KATALOG', requirement: 'FR-04', type: 'Positive', priority: 'P0' });
    const token = await h.apiToken('user');
    const { json } = await h.api('GET', '/books?per_page=3', { token });
    await openCatalog(page);
    for (const b of json.data) {
      await expect(h.card(page, new RegExp(b.title.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')))).toBeVisible();
    }
    await h.seeText(page, /Stok: \d+/);
    await evidence.snap('Katalog buku dengan sampul, penulis, stok, dan kategori');
  });

  test('TC015 Pencarian judul menampilkan buku yang cocok saja', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'PENCARIAN', requirement: 'FR-05', type: 'Positive', priority: 'P1' });
    await openCatalog(page);
    await search(page, 'Clean');
    await expect(h.card(page, /^Clean Code/)).toBeVisible();
    await h.notSeeText(page, 'Laskar Pelangi');
    await evidence.snap('Hasil pencarian "Clean" hanya Clean Code');
  });

  test('TC016 Pencarian penulis juga didukung', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'PENCARIAN', requirement: 'FR-05', type: 'Positive', priority: 'P2' });
    await openCatalog(page);
    await search(page, 'Pramoedya');
    await expect(h.card(page, /^Bumi Manusia/)).toBeVisible();
    await evidence.snap('Pencarian berdasarkan nama penulis');
  });

  test('TC017 Pencarian tanpa hasil menampilkan keadaan kosong', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'PENCARIAN', requirement: 'FR-05', type: 'Negative', priority: 'P2' });
    await openCatalog(page);
    await search(page, 'zzzz-tidak-ada');
    await h.seeText(page, 'Buku tidak ditemukan');
    await evidence.snap('Empty state: Buku tidak ditemukan');
  });

  test('TC018 Filter kategori hanya menampilkan buku kategori tersebut', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'FILTER', requirement: 'FR-05', type: 'Positive', priority: 'P1' });
    await openCatalog(page);
    await h.chip(page, 'Sejarah');
    await expect(h.card(page, /^Sapiens/)).toBeVisible();
    await expect(h.card(page, /^Sejarah Indonesia Modern/)).toBeVisible();
    await h.notSeeText(page, 'Clean Code');
    await evidence.snap('Filter kategori Sejarah');
  });

  test('TC019 Filter "Tersedia" menyembunyikan buku yang stoknya habis', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'FILTER', requirement: 'FR-05', type: 'Positive', priority: 'P1' });
    await openCatalog(page);
    await search(page, 'Filosofi');
    await expect(h.card(page, /^Filosofi Teras/)).toBeVisible();
    await h.seeText(page, 'Habis');
    await evidence.snap('Buku stok 0 tampil dengan label Habis');
    await h.chip(page, 'Tersedia');
    await h.seeText(page, 'Buku tidak ditemukan');
    await evidence.snap('Dengan filter Tersedia, buku stok habis tidak ditampilkan');
  });

  test('TC020 Urutkan Judul A–Z mengurutkan sesuai abjad', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'URUTAN', requirement: 'FR-05', type: 'Positive', priority: 'P3' });
    const token = await h.apiToken('user');
    const { json } = await h.api('GET', '/books?sort=title&per_page=1', { token });
    await openCatalog(page);
    await h.tap(page, /^Urutkan/);
    await page.getByRole('menuitem', { name: 'Judul A–Z' }).click();
    await page.waitForTimeout(1500);
    const first = page.locator('flt-semantics[role=group] [role=group], flt-semantics[role=group] [role=button]').first();
    await expect(first).toHaveAccessibleName(new RegExp('^' + json.data[0].title));
    await evidence.snap(`Urutan Judul A–Z, buku pertama "${json.data[0].title}"`);
  });

  test('TC021 Detail buku menampilkan informasi sesuai data server', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F05', featureName: 'DETAIL_BUKU', requirement: 'FR-06', type: 'Integration', priority: 'P1' });
    const token = await h.apiToken('user');
    const { json } = await h.api('GET', '/books/1', { token });
    const b = json.data;
    await openCatalog(page);
    await h.openCard(page, new RegExp('^' + b.title));
    await h.seeText(page, 'Detail Buku');
    for (const v of [b.code, b.publisher, String(b.publish_year), String(b.pages), b.shelf_location]) {
      await h.seeText(page, v);
    }
    await h.seeText(page, `Tersedia ${b.available_stock} dari ${b.stock} eksemplar`);
    await evidence.snap(`Detail ${b.code}: penerbit, tahun, halaman, rak sesuai API`);
  });
});
