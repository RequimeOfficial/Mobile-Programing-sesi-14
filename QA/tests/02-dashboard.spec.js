// M02 Dashboard — ringkasan anggota & admin dibandingkan dengan data API/database (F02).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M02', feature: 'F02', featureName: 'DASHBOARD', requirement: 'FR-03' };

test.describe('M02 Dashboard', () => {
  test('TC011 Beranda anggota menampilkan ringkasan sesuai data API', async ({ page, tc, evidence }) => {
    tc({ ...M, role: 'user', type: 'Integration', priority: 'P1' });
    const token = await h.apiToken('user');
    const { json } = await h.api('GET', '/dashboard', { token });
    const s = json.data.stats;

    await h.login(page, 'user');
    await h.seeText(page, 'Buku dipinjam');
    await h.seeText(page, `${s.borrowed_books} Buku dipinjam`);
    await h.seeText(page, `${s.remaining_quota} Sisa kuota`);
    await h.seeText(page, 'Buku Terbaru');
    await h.seeText(page, 'Peminjaman Aktif');
    for (const loan of json.data.active_loans) await h.seeText(page, loan.code);
    await evidence.snap(`Statistik beranda = API (dipinjam ${s.borrowed_books}, sisa kuota ${s.remaining_quota}) + peminjaman aktif`);
  });

  test('TC012 Dashboard admin menampilkan angka sesuai isi database', async ({ page, tc, evidence }) => {
    tc({ ...M, role: 'admin', type: 'Integration', priority: 'P1' });
    test.skip(!h.dbAvailable(), 'BLOCKED: MYSQL_CLI tidak diisi di .env');
    const count = (status) => h.dbScalar(`select count(*) from transactions where status='${status}'`);
    const expected = {
      'Menunggu persetujuan': count('pending'),
      'Sedang dipinjam': count('borrowed'),
      Dikembalikan: count('returned'),
      Anggota: h.dbScalar("select count(*) from users where role='user'"),
      'Judul buku': h.dbScalar('select count(*) from items where deleted_at is null'),
    };
    await h.login(page, 'admin');
    await h.seeText(page, 'Pengajuan Menunggu');
    for (const [label, value] of Object.entries(expected)) {
      await h.seeText(page, new RegExp(`(^|\\s)${value}\\s+${label}`));
    }
    await evidence.snap(`Angka dashboard admin cocok dengan database: ${JSON.stringify(expected)}`);
  });

  test('TC013 Chip kategori di beranda membuka katalog terfilter', async ({ page, tc, evidence }) => {
    tc({ ...M, role: 'user', type: 'Navigation', priority: 'P2' });
    await h.login(page, 'user');
    await page.getByRole('checkbox', { name: /^Sains/ }).first().click();
    await page.waitForTimeout(1200);
    await expect(page.getByRole('tab', { name: 'Katalog', selected: true })).toBeVisible();
    await expect(page.getByRole('checkbox', { name: 'Sains', exact: true }).last()).toBeChecked();
    await h.seeText(page, 'A Brief History of Time');
    await h.notSeeText(page, 'Laskar Pelangi');
    await evidence.snap('Katalog langsung terfilter kategori Sains dari beranda');
  });
});
