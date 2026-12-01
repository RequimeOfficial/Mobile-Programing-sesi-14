# QA BookRent — Metode QA Skill (Flutter)

Workspace pengujian aplikasi **BookRent** (frontend Flutter, Sesi 14) oleh Kelompok 2
(Ahmad Mofidur Robbiyal Aqla — 2495114006, Fadli Hasan — 2495114035, M Zakki Asshidiqi — 2495114054).
Alur kerja mengikuti dua skill QA: tahap 1 **Application Discovery**, lalu tahap 2 **QA Automation** dengan
Playwright, ditambah white-box `flutter test`.

📄 Laporan lengkap: [`../docs/Laporan-Frontend-QA-BookRent-Sesi14.pdf`](../docs/Laporan-Frontend-QA-BookRent-Sesi14.pdf)

## Struktur

```
QA/
├── discovery/        Tahap 1: QA_Handover.md, data/discovery.json, screenshots/ (25 halaman)
├── tests/            00–09 *.spec.js per modul + helpers.js
├── lib/              env.js, fixtures.js (bukti screenshot & log), global-setup.js
├── evidence/run1/    Bukti eksekusi awal (JSON hasil, evidence.jsonl, logs.jsonl, screenshot, flutter test)
├── evidence/run2/    Bukti retest & regresi
├── screenshots/      Screenshot Run 2, format TC_ROLE_FITUR_STEPxx_STATUS.png
├── bugs/bugs.json    Bug, severity, priority, langkah reproduksi, perbaikan, status retest
├── fixtures/         Gambar contoh untuk uji unggah sampul & foto profil
├── reports/          Laporan DOCX/PDF
└── scripts/          serve.js, discover.js, reset-db.js, build_report.py, docx_to_pdf.ps1
```

## Menjalankan ulang

```bash
# 1. Backend Sesi 13 dengan database khusus uji (dari folder backend/public)
#    DB_DATABASE=bookrent_qa php -S 127.0.0.1:8001 ../vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php
# 2. Build web aplikasi (dari root proyek Flutter)
flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL=http://127.0.0.1:8001/api
# 3. Folder QA
cp .env.example .env        # isi password akun uji dari seeder backend
npm run setup               # Playwright + Chromium
npm run serve               # menyajikan build/web di http://127.0.0.1:5500 (terminal terpisah)
npm run db:reset            # kembalikan bookrent_qa ke data seeder (hanya database *_qa)
npm run test:env            # TC000
npm test                    # seluruh test case
npm run discover            # (opsional) ulangi Application Discovery
```

White-box (root proyek Flutter): `flutter test`

Laporan dibuat ulang dari data eksekusi: `python scripts/build_report.py`, lalu
`powershell -ExecutionPolicy Bypass -File scripts/docx_to_pdf.ps1`.

`.env`, `results/`, dan `archive/` tidak di-commit (berisi kredensial atau hasil sementara).
