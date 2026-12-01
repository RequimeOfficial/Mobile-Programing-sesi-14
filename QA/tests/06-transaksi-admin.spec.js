// M06 Persetujuan, Pengambilan, Pengembalian & Denda (admin) (F07, F08).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');

const M = { module: 'M06', role: 'admin' };

/** Buat pengajuan lewat API sebagai kondisi awal pengujian. */
async function createLoan(role, bookIds) {
  const token = await h.apiToken(role);
  const res = await h.api('POST', '/loans', { token, body: { book_ids: bookIds, notes: 'Data uji QA' } });
  expect(res.status, JSON.stringify(res.json)).toBe(201);
  return res.json.data;
}

async function openLoan(page, code, filter) {
  await h.login(page, 'admin');
  await h.goTab(page, 'Transaksi');
  await h.chip(page, filter);
  await h.typeInto(page, 'Cari kode transaksi', code);
  await page.waitForTimeout(1500);
  await h.openCard(page, new RegExp('^' + code));
  await h.seeText(page, 'Detail Peminjaman');
}

const stock = (id) => Number(h.dbScalar(`select available_stock from items where id=${id}`));

test.describe('M06 Transaksi (Admin)', () => {
  test('TC035 Menolak pengajuan wajib menyertakan alasan', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F07', featureName: 'PENOLAKAN', requirement: 'FR-09', type: 'Workflow', priority: 'P0' });
    // anggota@ membatalkan pengajuan di TC033 sehingga kuotanya kembali
    const loan = await createLoan('user', [4]);
    await openLoan(page, loan.code, 'Menunggu');
    await h.tap(page, 'Tolak', true);
    await h.dialogTap(page, 'Tolak');
    await h.seeText(page, 'Alasan penolakan wajib diisi.');
    await evidence.snap('Alasan penolakan kosong ditolak');
    await h.typeInto(page, 'Alasan penolakan', 'Kartu anggota belum diperpanjang');
    await h.dialogTap(page, 'Tolak');
    await h.seeText(page, 'Pengajuan ditolak.');
    await h.seeText(page, 'Ditolak');
    await h.seeText(page, 'Kartu anggota belum diperpanjang');
    await evidence.snap('Status Ditolak beserta alasannya');
    if (h.dbAvailable()) {
      expect(h.dbScalar(`select count(*) from notifications n join transactions t on t.id=n.transaction_id where t.code='${loan.code}' and n.type='loan_rejected'`)).toBe('1');
    }
  });

  test('TC036 Menyetujui pengajuan mengurangi stok tersedia', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F07', featureName: 'PERSETUJUAN', requirement: 'FR-09', type: 'Workflow', priority: 'P0' });
    const code = h.dbScalar("select code from transactions where status='pending' and user_id=(select id from users where email='budi@bookrent.test') order by id desc limit 1");
    const before = stock(10); // Sapiens
    await openLoan(page, code, 'Menunggu');
    await evidence.snap('Detail pengajuan dari anggota (TC029) dengan tombol Tolak/Setujui');
    await h.tap(page, 'Setujui', true);
    await h.typeInto(page, 'Catatan untuk anggota', 'Ambil di meja sirkulasi');
    await h.dialogTap(page, 'Setujui');
    await h.seeText(page, 'Pengajuan disetujui.');
    await h.seeText(page, 'Disetujui');
    await h.seeText(page, /Silakan ambil buku di perpustakaan sebelum/);
    await evidence.snap('Status Disetujui dengan batas waktu pengambilan');
    expect(stock(10)).toBe(before - 1);
  });

  test('TC037 Konfirmasi pengambilan menetapkan jatuh tempo 7 hari', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F08', featureName: 'PENGAMBILAN', requirement: 'FR-10', type: 'Workflow', priority: 'P0' });
    const code = h.dbScalar("select code from transactions where status='approved' order by id desc limit 1");
    await openLoan(page, code, 'Disetujui');
    await h.tap(page, 'Konfirmasi Pengambilan');
    await h.dialogTap(page, 'Konfirmasi');
    await h.seeText(page, 'Buku tercatat sudah diambil.');
    await h.seeText(page, 'Dipinjam');
    const due = h.dbScalar(`select datediff(due_date, borrow_date) from transactions where code='${code}'`);
    expect(due).toBe('7');
    await evidence.snap('Status Dipinjam, jatuh tempo 7 hari dari tanggal pinjam');
  });

  test('TC038 Pengembalian tepat waktu tanpa denda & stok kembali', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F08', featureName: 'PENGEMBALIAN', requirement: 'FR-10', type: 'Workflow', priority: 'P0' });
    const code = h.dbScalar("select code from transactions where status='borrowed' and user_id=(select id from users where email='budi@bookrent.test') order by id desc limit 1");
    const before = stock(10);
    await openLoan(page, code, 'Dipinjam');
    await h.tap(page, 'Catat Pengembalian');
    await h.seeText(page, 'Tepat waktu');
    await evidence.snap('Form pengembalian: kondisi Baik, tepat waktu, denda Rp0');
    await h.tap(page, 'Simpan', true);
    await h.dialogTap(page, 'Simpan');
    await h.seeText(page, 'Pengembalian buku berhasil dicatat.');
    await h.seeText(page, 'Dikembalikan');
    await h.seeText(page, 'Tidak ada');
    await evidence.snap('Status Dikembalikan tanpa denda');
    expect(stock(10)).toBe(before + 1);
  });

  test('TC039 Pengembalian terlambat & rusak menghitung denda, lalu denda dilunasi', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F08', featureName: 'DENDA', requirement: 'FR-11', type: 'Workflow', priority: 'P0' });
    // Siti meminjam 2 buku (seeder). Mundurkan tanggal agar terlambat 3 hari.
    h.dbExec("update transactions set borrow_date=date_sub(curdate(), interval 10 day), due_date=date_sub(curdate(), interval 3 day) where code like 'BR-%' and status='borrowed' and user_id=(select id from users where email='siti@bookrent.test')");
    const code = h.dbScalar("select code from transactions where status='borrowed' and user_id=(select id from users where email='siti@bookrent.test') limit 1");
    await openLoan(page, code, 'Dipinjam');
    await h.tap(page, 'Catat Pengembalian');
    await h.seeText(page, '3 hari × Rp1.000 × 2 buku');
    await page.getByRole('button', { name: 'Rusak' }).last().click();
    await h.typeInto(page, 'Denda kerusakan', '15000');
    await h.seeText(page, 'Rp21.000');
    await evidence.snap('Terlambat 3 hari (Rp6.000) + rusak (Rp15.000) = Rp21.000');
    await h.tap(page, 'Simpan', true);
    await h.dialogTap(page, 'Simpan');
    await h.seeText(page, 'Pengembalian buku berhasil dicatat.');
    await h.seeText(page, 'Rp21.000 (belum dibayar)');
    await evidence.snap('Transaksi dikembalikan dengan denda belum dibayar');
    await h.tap(page, 'Konfirmasi Denda Lunas');
    await h.dialogTap(page, 'Lunas');
    await h.seeText(page, 'Pembayaran denda dikonfirmasi.');
    await h.seeText(page, 'Rp21.000 (lunas)');
    await evidence.snap('Denda berstatus lunas');
    expect(h.dbScalar(`select concat(cast(total_fine as unsigned),'|',fine_status) from transactions where code='${code}'`)).toBe('21000|paid');
  });

  test('TC040 Pencarian transaksi berdasarkan nama anggota', async ({ page, tc, evidence }) => {
    tc({ ...M, feature: 'F07', featureName: 'CARI_TRANSAKSI', requirement: 'FR-09', type: 'Positive', priority: 'P2' });
    await h.login(page, 'admin');
    await h.goTab(page, 'Transaksi');
    await h.chip(page, 'Semua');
    await h.typeInto(page, 'Cari kode transaksi', 'Siti');
    await page.waitForTimeout(1500);
    await h.seeText(page, 'Siti Rahmawati');
    await h.notSeeText(page, 'Budi Santoso');
    await evidence.snap('Hasil pencarian transaksi milik Siti');
  });
});
