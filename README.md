# BookRent — Frontend Flutter (Sesi 14)

Aplikasi mobile **BookRent** untuk peminjaman dan pengembalian buku perpustakaan, dibangun dengan
Flutter dan terhubung ke **BookRent REST API** (Laravel 12 + Sanctum) dari Sesi 13.
Repositori ini berisi kode frontend sekaligus hasil pengujian dengan **metode QA Skill**
(Application Discovery → QA Automation) beserta dokumentasi aplikasi bergambar.

**Kelompok 2 — Mini Project Pemrograman Mobile 2026**

| Nama | NIM | Peran |
|---|---|---|
| Ahmad Mofidur Robbiyal Aqla | 2495114006 | Ketua |
| Fadli Hasan | 2495114035 | Anggota |
| M Zakki Asshidiqi | 2495114054 | Anggota |

Program Studi S1 Teknik Informatika, Fakultas Teknologi Informasi,
Universitas Hasyim Asy'ari Tebuireng Jombang.

📄 **Laporan hasil frontend & pengujian:** [`docs/Laporan-Frontend-QA-BookRent-Sesi14.pdf`](docs/Laporan-Frontend-QA-BookRent-Sesi14.pdf)
🔗 Backend (Sesi 13): https://github.com/RequimeOfficial/Mobile-Programing-sesi-13

## Fitur

| No | Target | Anggota (User) | Admin |
|---|---|---|---|
| 1 | Register / Login / Logout | registrasi, login, sesi tersimpan, logout | login, logout |
| 2 | Dashboard | statistik pinjaman, sisa kuota, denda, pengingat jatuh tempo, kategori, buku terbaru | statistik transaksi & stok, pengajuan menunggu, buku terpopuler |
| 3 | Kategori & data buku | katalog per kategori | kelola kategori (tambah/ubah/hapus) |
| 4 | CRUD buku + upload gambar | – | tambah, ubah, hapus buku, unggah sampul |
| 5 | Search / filter / detail | cari judul/penulis/ISBN, filter kategori & ketersediaan, urutan, detail | sama |
| 6 | Pengajuan peminjaman | daftar pinjam (maks. 3 buku), ajukan, batalkan | – |
| 7 | Persetujuan / penolakan | – | setujui (catatan), tolak (alasan wajib) |
| 8 | Pengembalian & status | lacak status lewat timeline | konfirmasi pengambilan, catat pengembalian (kondisi & denda), konfirmasi denda lunas |
| 9 | Notifikasi & riwayat | notifikasi + badge, riwayat | notifikasi pengajuan baru, riwayat semua transaksi |
| 10 | Profil | ubah profil, foto, password | + data anggota (aktif/nonaktifkan akun) |

## Teknologi & struktur

Flutter 3.47 (Dart 3.13), Riverpod 3 (state), Dio (HTTP + token Bearer), shared_preferences
(menyimpan token), image_picker (sampul & foto), intl (format rupiah/tanggal).

```
lib/
├── core/        config.dart (alamat API), api_client.dart (Dio + error), theme.dart, format.dart
├── models/      models.dart (User, Category, Book, Loan, LoanDetail, AppNotification, LoanStatus)
├── data/        repository.dart (semua endpoint API), providers.dart (sesi, daftar pinjam, data bersama)
├── widgets/     common.dart (sampul buku, status chip, kartu statistik, daftar berhalaman, dialog)
└── pages/       auth/, dashboard/, books/, loans/, categories/, members/, profile/, notifications, history
test/            unit & widget test (model, format, aturan daftar pinjam, validasi login)
QA/              workspace pengujian metode QA Skill (Playwright)
docs/            laporan PDF/DOCX
```

## Menjalankan aplikasi

1. Jalankan backend Sesi 13 (lihat README backend), misalnya:
   ```bash
   php artisan serve --host=0.0.0.0 --port=8000
   ```
2. Jalankan aplikasi dan arahkan ke alamat API:
   ```bash
   flutter pub get
   # emulator Android (alamat default 10.0.2.2 = komputer host)
   flutter run
   # perangkat fisik / web: tentukan alamat API
   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
   ```
3. Akun contoh dari seeder backend: `admin@bookrent.test` (admin) dan `anggota@bookrent.test` (anggota).
   Password ada di README backend.

Build APK: `flutter build apk --release --dart-define=API_BASE_URL=http://<ip-server>:8000/api`

## Pengujian (metode QA Skill)

| Tahap | Alat | Hasil |
|---|---|---|
| Application Discovery | Playwright (penjelajah read-only) | 25 halaman, inventaris fitur, matriks hak akses — `QA/discovery/` |
| QA Automation (black-box) | Playwright + Chromium, layar ponsel 412×915 | lihat ringkasan di laporan & `QA/README.md` |
| White-box | `flutter test` | unit & widget test di `test/` |

Langkah menjalankan ulang ada di [`QA/README.md`](QA/README.md).
