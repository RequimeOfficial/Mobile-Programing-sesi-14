// M01 Autentikasi — login, registrasi, logout, sesi (F01).
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');
const { credentials } = require('../lib/env');

const M = { module: 'M01', feature: 'F01' };

test.describe('M01 Autentikasi', () => {
  test('TC001 Login anggota dengan data valid membuka Beranda', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGIN', role: 'user', requirement: 'FR-01', type: 'Positive', priority: 'P0' });
    const { user, pass } = credentials('user');
    await h.openApp(page);
    await h.typeInto(page, 'Email', user);
    await h.typeInto(page, 'Password', pass);
    await evidence.snap('Form login diisi akun anggota (password tersamar)');
    await h.tap(page, 'Masuk', true);
    await expect(page.getByRole('tab', { name: 'Beranda' })).toBeVisible({ timeout: 20_000 });
    await h.seeText(page, 'Halo, Anggota');
    await h.seeText(page, 'ANGGOTA');
    await evidence.snap('Login berhasil, Beranda anggota tampil dengan badge ANGGOTA');
  });

  test('TC002 Login admin dengan data valid membuka Dashboard Admin', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGIN', role: 'admin', requirement: 'FR-01', type: 'Positive', priority: 'P0' });
    await h.login(page, 'admin');
    await h.seeText(page, 'Dashboard Admin');
    for (const t of ['Dashboard', 'Buku', 'Transaksi', 'Profil']) {
      await expect(page.getByRole('tab', { name: t })).toBeVisible();
    }
    await evidence.snap('Login admin berhasil, menu Dashboard/Buku/Transaksi/Profil tampil');
  });

  test('TC003 Login dengan field kosong menampilkan pesan wajib diisi', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGIN', role: 'public', requirement: 'FR-01', type: 'Negative', priority: 'P1' });
    await h.openApp(page);
    await h.tap(page, 'Masuk', true);
    await h.seeText(page, 'Email wajib diisi.');
    await h.seeText(page, 'Password wajib diisi.');
    await evidence.snap('Validasi field kosong pada form login');
  });

  test('TC004 Login dengan format email salah ditolak di sisi aplikasi', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGIN', role: 'public', requirement: 'FR-01', type: 'Negative', priority: 'P2' });
    await h.openApp(page);
    await h.typeInto(page, 'Email', 'anggota-bookrent.test');
    await h.typeInto(page, 'Password', 'apa saja');
    await h.tap(page, 'Masuk', true);
    await h.seeText(page, 'Format email tidak valid.');
    await evidence.snap('Validasi format email');
  });

  test('TC005 Login dengan password salah menampilkan pesan dari server', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGIN', role: 'public', requirement: 'FR-01', type: 'Negative', priority: 'P1' });
    await h.loginWith(page, credentials('user').user, 'PasswordSalah123');
    await h.seeText(page, 'Email atau password salah.');
    await expect(page.getByRole('tab')).toHaveCount(0);
    await evidence.snap('Login ditolak: Email atau password salah');
  });

  test('TC006 Registrasi anggota baru berhasil dan langsung masuk', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'REGISTRASI', role: 'public', requirement: 'FR-02', type: 'Positive', priority: 'P0' });
    const email = `${h.uniq('qa')}@bookrent.test`;
    await h.openApp(page);
    await h.tap(page, 'Daftar sebagai anggota');
    await h.typeInto(page, 'Nama lengkap', 'Pengguna Uji QA');
    await h.typeInto(page, 'Email', email);
    await h.typeInto(page, 'No. HP', '081234567890');
    await h.typeInto(page, 'Alamat', 'Tebuireng, Jombang');
    await h.typeInto(page, 'Password', 'Rahasia123');
    await h.typeInto(page, 'Konfirmasi password', 'Rahasia123');
    await evidence.snap('Form registrasi diisi data valid');
    await h.tap(page, 'Daftar', true);
    await expect(page.getByRole('tab', { name: 'Beranda' })).toBeVisible({ timeout: 20_000 });
    await h.seeText(page, 'Halo, Pengguna');
    await h.seeText(page, /AGT-\d{4}-\d{4}/);
    await evidence.snap('Registrasi berhasil, langsung masuk Beranda dengan nomor anggota');
    if (h.dbAvailable()) {
      expect(h.dbScalar(`select concat(role,'|',is_active) from users where email='${email}'`)).toBe('user|1');
    }
  });

  test('TC007 Registrasi dengan email yang sudah terdaftar ditolak', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'REGISTRASI', role: 'public', requirement: 'FR-02', type: 'Negative', priority: 'P1' });
    await h.openApp(page);
    await h.tap(page, 'Daftar sebagai anggota');
    await h.typeInto(page, 'Nama lengkap', 'Duplikat');
    await h.typeInto(page, 'Email', credentials('user').user);
    await h.typeInto(page, 'Password', 'Rahasia123');
    await h.typeInto(page, 'Konfirmasi password', 'Rahasia123');
    await h.tap(page, 'Daftar', true);
    await h.seeText(page, /email.*(sudah|digunakan|terdaftar|taken)/i);
    await expect(page.getByRole('tab')).toHaveCount(0);
    await evidence.snap('Pesan email sudah dipakai tampil di bawah field Email');
  });

  test('TC008 Registrasi: batas panjang password (7 karakter) & konfirmasi tidak sama', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'REGISTRASI', role: 'public', requirement: 'FR-02', type: 'Boundary', priority: 'P2' });
    await h.openApp(page);
    await h.tap(page, 'Daftar sebagai anggota');
    await h.typeInto(page, 'Nama lengkap', 'Uji Batas');
    await h.typeInto(page, 'Email', `${h.uniq('batas')}@bookrent.test`);
    await h.typeInto(page, 'Password', '1234567');
    await h.typeInto(page, 'Konfirmasi password', '7654321');
    await h.tap(page, 'Daftar', true);
    await h.seeText(page, 'Password minimal 8 karakter.');
    await h.seeText(page, 'Konfirmasi password tidak sama.');
    await evidence.snap('Password 7 karakter ditolak, konfirmasi berbeda ditolak');
  });

  test('TC009 Sesi login tetap tersimpan setelah halaman dimuat ulang', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'SESI', role: 'user', requirement: 'FR-01', type: 'Positive', priority: 'P2' });
    await h.login(page, 'user');
    await page.reload();
    await expect(page.getByRole('tab', { name: 'Beranda' })).toBeVisible({ timeout: 20_000 });
    await evidence.snap('Setelah reload, pengguna tetap login (token tersimpan)');
  });

  test('TC010 Logout menghapus sesi dan kembali ke halaman login', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'LOGOUT', role: 'user', requirement: 'FR-01', type: 'Positive', priority: 'P1' });
    await h.login(page, 'user');
    await h.goTab(page, 'Profil');
    await h.tap(page, 'Keluar');
    await evidence.snap('Dialog konfirmasi keluar');
    await h.dialogTap(page, 'Keluar');
    await expect(h.button(page, 'Masuk', true)).toBeVisible({ timeout: 15_000 });
    await page.reload();
    await expect(h.button(page, 'Masuk', true)).toBeVisible({ timeout: 20_000 });
    await evidence.snap('Setelah logout & reload, aplikasi tetap di halaman login');
  });
});
