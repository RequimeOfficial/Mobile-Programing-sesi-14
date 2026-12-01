# Application Discovery & QA Handover — BookRent (Frontend Flutter)

Tahap 1 metode QA Skill (*application-discovery-qa-documentation*). Dokumen ini menjadi acuan
tahap 2 (*website-qa-automation-architect*). Sumber: dokumen perancangan Sesi 12, kode backend
Sesi 13, kode frontend Sesi 14, dan hasil penjelajahan aplikasi (`scripts/discover.js`, 25 halaman,
`discovery/data/discovery.json`, screenshot di `discovery/screenshots/`).

## 1. Application Overview

| Item | Keterangan |
|---|---|
| Nama | BookRent — aplikasi peminjaman & pengembalian buku perpustakaan |
| Jenis | Aplikasi mobile Flutter (Android) + build web untuk pengujian otomatis |
| Backend | BookRent REST API (Laravel 12 + Sanctum + MySQL), Sesi 13 |
| Aktor | Publik (belum login), Anggota (`user`), Admin perpustakaan (`admin`) |
| Navigasi | Bottom navigation 4 tab per role, halaman turunan dengan tombol kembali |
| Lingkungan uji | Frontend `http://127.0.0.1:5500` (build web), API `http://127.0.0.1:8001/api` dengan database `bookrent_qa` |

## 2. Page Inventory (hasil discovery)

| ID | Halaman | Aktor | Akses |
|---|---|---|---|
| P01 | Login | Publik | awal aplikasi |
| P02 | Registrasi anggota | Publik | Login → "Daftar sebagai anggota" |
| U01 / A01 | Beranda anggota / Dashboard admin | User / Admin | tab 1 |
| U02 / A02 | Katalog Buku / Kelola Buku | User / Admin | tab 2 |
| U03 / A03 | Detail Buku | Semua | ketuk kartu buku |
| A04 | Kelola Kategori | Admin | ikon kategori di Kelola Buku, atau Profil → Kelola Kategori |
| A05 | Form Tambah/Ubah Buku | Admin | tombol Tambah Buku / ikon edit |
| — | Daftar Pinjam | User | tombol mengambang "Daftar Pinjam" |
| U06 / A06 | Peminjaman Saya / Transaksi Peminjaman | User / Admin | tab 3 |
| U07 / A07 | Detail Peminjaman | Semua | ketuk kartu transaksi |
| — | Catat Pengembalian | Admin | Detail transaksi berstatus Dipinjam |
| U08 / A08 | Riwayat Peminjaman | Semua | ikon riwayat / menu Profil |
| U09 / A09 | Notifikasi | Semua | ikon lonceng |
| U10 / A10 | Profil | Semua | tab 4 |
| U11 / A11 | Ubah Profil | Semua | Profil → Ubah Profil |
| U12 / A12 | Ubah Password | Semua | Profil → Ubah Password |
| A13 | Data Anggota | Admin | Profil → Data Anggota |

## 3. Feature Inventory

| Feature ID | Fitur (target Sesi 13/14) | Halaman | Status |
|---|---|---|---|
| F01 | Registrasi, login, logout, sesi tersimpan | P01, P02, Profil | Ready for Testing |
| F02 | Dashboard anggota & admin | U01, A01 | Ready for Testing |
| F03 | Kategori & data buku | U02, A02, A04 | Ready for Testing |
| F04 | CRUD buku + unggah sampul, CRUD kategori | A02–A05 | Ready for Testing |
| F05 | Pencarian, filter, urutan, detail buku | U02, U03 | Ready for Testing |
| F06 | Pengajuan & pembatalan peminjaman | U02, Daftar Pinjam, U07 | Ready for Testing |
| F07 | Persetujuan / penolakan | A06, A07 | Ready for Testing |
| F08 | Pengambilan, pengembalian, denda | A07, Catat Pengembalian | Ready for Testing |
| F09 | Notifikasi & riwayat | U08, U09, A08, A09 | Ready for Testing |
| F10 | Profil, foto, password, data anggota | U10–U12, A10–A13 | Ready for Testing |
| NFR | Tampilan layar ponsel/tablet, error koneksi, sesi kedaluwarsa, aksesibilitas | semua | Ready for Testing |

Di luar scope: laporan/ekspor admin (belum ada endpoint), notifikasi push perangkat, pembayaran denda
daring (denda dikonfirmasi lunas oleh admin).

## 4. Role Permission Matrix

| Aksi | Publik | Anggota | Admin |
|---|:-:|:-:|:-:|
| Login / registrasi | ✔ | – | – |
| Lihat katalog & detail buku | – | ✔ | ✔ |
| Daftar pinjam & ajukan peminjaman | – | ✔ | ✖ (403) |
| Batalkan pengajuan sendiri (status Menunggu) | – | ✔ | – |
| Tambah/ubah/hapus buku, unggah sampul, kelola kategori | – | ✖ (403) | ✔ |
| Setujui/tolak, konfirmasi pengambilan, catat pengembalian, konfirmasi denda | – | ✖ (403) | ✔ |
| Lihat transaksi | – | milik sendiri | semua |
| Data anggota & aktif/nonaktifkan akun | – | ✖ | ✔ |
| Notifikasi, riwayat, profil, password | – | ✔ | ✔ |

## 5. Business Rules (dari backend Sesi 13)

| ID | Aturan |
|---|---|
| BR-01 | Maksimal 3 buku aktif per anggota (status Menunggu, Disetujui, Dipinjam, Terlambat) |
| BR-02 | Buku dengan stok tersedia 0 atau nonaktif tidak dapat diajukan |
| BR-03 | Anggota dengan denda belum dibayar / pinjaman terlambat tidak dapat mengajukan |
| BR-04 | Stok tersedia berkurang saat disetujui, kembali saat dikembalikan (buku hilang mengurangi stok total) |
| BR-05 | Batas pengambilan 2 hari setelah disetujui; lama pinjam 7 hari sejak diambil |
| BR-06 | Denda keterlambatan Rp1.000 per buku per hari + denda kerusakan/kehilangan yang diisi admin |
| BR-07 | Penolakan wajib menyertakan alasan |
| BR-08 | Buku yang sedang dipinjam/diajukan dan kategori yang masih berisi buku tidak dapat dihapus |
| BR-09 | Akun nonaktif tidak dapat login; tokennya dicabut |

## 6. Application Flow (status transaksi)

```
Anggota: Katalog → Daftar Pinjam → Ajukan ──► [Menunggu] ──batal──► [Dibatalkan]
Admin:                                   [Menunggu] ──tolak (alasan)──► [Ditolak]
                                         [Menunggu] ──setujui──► [Disetujui] ──ambil──► [Dipinjam]
                                         [Dipinjam] ──lewat jatuh tempo──► [Terlambat]
                                         [Dipinjam/Terlambat] ──catat pengembalian──► [Dikembalikan] (+denda)
                                         denda belum dibayar ──konfirmasi lunas──► lunas
Setiap perubahan status mengirim notifikasi ke anggota; pengajuan baru mengirim notifikasi ke admin.
```

## 7. Akun uji & data awal

Akun diambil dari seeder backend dan disimpan di `QA/.env` (tidak di-commit): 1 admin dan 3 anggota
(anggota@, siti@, budi@). Seeder menyediakan 6 kategori, 14 buku (1 buku stok 0), dan 4 transaksi
contoh (Dikembalikan, Dipinjam, Ditolak, Menunggu). Database `bookrent_qa` dikembalikan ke kondisi
seeder sebelum setiap putaran pengujian (`npm run db:reset`).

## 8. Catatan untuk tahap QA Automation

- Flutter web menggambar UI di canvas; aplikasi menyalakan pohon semantics saat berjalan di web,
  sehingga Playwright menemukan elemen lewat role & label aksesibilitas (sama seperti pembaca layar).
- Temuan awal discovery: label kartu buku terbaca ganda oleh pembaca layar (judul pada sampul +
  judul teks). Dijadikan test case aksesibilitas (TC054).
- Screenshot di `discovery/screenshots/` diambil ulang setelah Run 2 (versi aplikasi final, tanpa masker
  pada isian password karena Flutter sudah menampilkannya sebagai titik).
- Build web perlu `--no-web-resources-cdn` agar CanvasKit dimuat dari server lokal, tidak dari CDN.
