// M08 Profil & Data Anggota (F10).
const path = require('path');
const { test, expect } = require('../lib/fixtures');
const h = require('./helpers');
const { credentials } = require('../lib/env');

const M = { module: 'M08', feature: 'F10', requirement: 'FR-13' };
const PHOTO = path.join(__dirname, '..', 'fixtures', 'sample-photo.jpg');

test.describe('M08 Profil & Data Anggota', () => {
  test('TC045 Ubah profil (nama & no. HP) tersimpan', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'UBAH_PROFIL', role: 'user2', type: 'Positive', priority: 'P1' });
    await h.login(page, 'user2');
    await h.goTab(page, 'Profil');
    await h.tap(page, 'Ubah Profil');
    await h.typeInto(page, 'Nama lengkap', 'Siti Rahmawati Putri');
    await h.typeInto(page, 'No. HP', '085712345678');
    await evidence.snap('Form ubah profil');
    await h.tap(page, 'Simpan', true);
    await h.seeText(page, 'Profil berhasil diperbarui.');
    await h.seeText(page, 'Siti Rahmawati Putri');
    await h.seeText(page, '085712345678');
    await evidence.snap('Profil menampilkan data terbaru');
  });

  test('TC046 Ubah email ke email anggota lain ditolak', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'UBAH_PROFIL', role: 'user2', type: 'Negative', priority: 'P2' });
    await h.login(page, 'user2');
    await h.goTab(page, 'Profil');
    await h.tap(page, 'Ubah Profil');
    await h.typeInto(page, 'Email', credentials('user').user);
    await h.tap(page, 'Simpan', true);
    await h.seeText(page, /email.*(sudah|digunakan|terdaftar|taken)/i);
    await evidence.snap('Email duplikat ditolak pada ubah profil');
  });

  test('TC047 Ubah password: password lama salah ditolak, yang benar berhasil', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'PASSWORD', role: 'user2', type: 'Workflow', priority: 'P1' });
    const { user, pass } = credentials('user2');
    const NEW = 'SitiBaru2026';
    await h.login(page, 'user2');
    await h.goTab(page, 'Profil');
    await h.tap(page, 'Ubah Password');
    await h.typeInto(page, 'Password lama', 'BukanPassword1');
    await h.typeInto(page, 'Password baru', NEW);
    await h.typeInto(page, 'Konfirmasi password baru', NEW);
    await h.tap(page, 'Simpan Password');
    await h.seeText(page, 'Password lama tidak sesuai.');
    await evidence.snap('Password lama salah ditolak');
    await h.typeInto(page, 'Password lama', pass);
    await h.tap(page, 'Simpan Password');
    await h.seeText(page, 'Password berhasil diubah.');
    await h.logout(page);
    await h.loginWith(page, user, NEW);
    await expect(page.getByRole('tab', { name: 'Beranda' })).toBeVisible({ timeout: 20_000 });
    await evidence.snap('Login dengan password baru berhasil');
    // kembalikan password agar data uji tetap konsisten
    const login = await h.api('POST', '/login', { body: { email: user, password: NEW } });
    const res = await h.api('PUT', '/profile/password', {
      token: login.json.data.token,
      body: { current_password: NEW, password: pass, password_confirmation: pass },
    });
    expect(res.status).toBe(200);
  });

  test('TC048 Unggah foto profil', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'FOTO_PROFIL', role: 'user', type: 'Positive', priority: 'P2' });
    await h.login(page, 'user');
    await h.goTab(page, 'Profil');
    await h.chooseFile(page, () => h.tap(page, 'Ganti foto profil'), PHOTO);
    await h.seeText(page, 'Foto profil berhasil diperbarui.');
    await page.waitForTimeout(1500);
    await evidence.snap('Foto profil tampil setelah diunggah');
    expect(h.dbScalar("select photo is not null from users where email='anggota@bookrent.test'")).toBe('1');
  });

  test('TC049 Admin menonaktifkan anggota sehingga anggota tidak dapat login', async ({ page, tc, evidence }) => {
    tc({ ...M, featureName: 'DATA_ANGGOTA', role: 'admin', requirement: 'FR-14', type: 'Workflow', priority: 'P1' });
    await h.login(page, 'admin');
    await h.goTab(page, 'Profil');
    await h.tap(page, 'Data Anggota');
    await h.typeInto(page, 'Cari nama', 'Budi');
    await page.waitForTimeout(1500);
    await h.openCard(page, /Budi Santoso/);
    await evidence.snap('Detail anggota: total transaksi, aktif, denda');
    await h.tap(page, 'Nonaktifkan Akun');
    await h.dialogTap(page, 'Nonaktifkan');
    await h.seeText(page, 'Akun dinonaktifkan.');
    await h.seeText(page, 'Nonaktif');
    await evidence.snap('Status anggota menjadi Nonaktif');

    const other = await page.context().browser().newPage({ viewport: page.viewportSize() });
    await h.loginWith(other, credentials('user3').user, credentials('user3').pass);
    await h.seeText(other, 'Akun Anda dinonaktifkan. Silakan hubungi admin perpustakaan.');
    await other.screenshot({ path: path.join(__dirname, '..', 'results', 'TC049_budi_login_ditolak.png') });
    await other.close();

    await h.openCard(page, /Budi Santoso/);
    await h.tap(page, 'Aktifkan Akun');
    await h.dialogTap(page, 'Aktifkan');
    await h.seeText(page, 'Akun diaktifkan.');
    await evidence.snap('Akun diaktifkan kembali');
  });
});
