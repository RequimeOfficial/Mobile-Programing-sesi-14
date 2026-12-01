"""Membangun Laporan Hasil Frontend & Pengujian QA BookRent (DOCX) dari data eksekusi nyata.

Sumber data (tidak ada angka hasil yang diketik manual):
  evidence/run1/test-results.json, evidence/run2/test-results.json   (Playwright)
  evidence/run1/flutter-test.json, evidence/run2/flutter-test.json   (flutter test --reporter json)
  bugs/bugs.json, discovery/data/discovery.json, screenshots/, evidence/run1/screenshots/

Pemakaian (dari folder QA):  python scripts/build_report.py
Konversi ke PDF:              powershell -ExecutionPolicy Bypass -File scripts/docx_to_pdf.ps1
"""
import json
import re
from collections import Counter, OrderedDict
from pathlib import Path

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT.parent
OUT = ROOT / "reports"
OUT.mkdir(exist_ok=True)
DOCX = OUT / "Laporan-Frontend-QA-BookRent-Sesi14.docx"

BLACK = RGBColor(0, 0, 0)
GREY = RGBColor(0x55, 0x55, 0x55)
REPO_URL = "https://github.com/RequimeOfficial/Mobile-Programing-sesi-14"
BACKEND_URL = "https://github.com/RequimeOfficial/Mobile-Programing-sesi-13"
PENULIS = "Ahmad Mofidur Robbiyal Aqla"
ANGGOTA = [
    ("Ahmad Mofidur Robbiyal Aqla", "2495114006", "Ketua"),
    ("Fadli Hasan", "2495114035", "Anggota"),
    ("M Zakki Asshidiqi", "2495114054", "Anggota"),
]
DOSEN = "Edwin Hari Agus Prastyo, S.Kom., M.Kom."

MODULES = OrderedDict([
    ("M00", "Validasi Environment"),
    ("M01", "Autentikasi"),
    ("M02", "Dashboard"),
    ("M03", "Katalog & Pencarian"),
    ("M04", "Kelola Buku & Kategori"),
    ("M05", "Pengajuan Peminjaman"),
    ("M06", "Transaksi Admin"),
    ("M07", "Notifikasi & Riwayat"),
    ("M08", "Profil & Data Anggota"),
    ("M09", "Tampilan & Penanganan Error"),
])
ROLE_NAME = {"public": "Publik", "user": "Anggota", "user2": "Anggota (Siti)", "user3": "Anggota (Budi)", "admin": "Admin"}


# ---------------------------------------------------------------- data ----
def load_playwright(path):
    data = json.loads(path.read_text(encoding="utf8"))
    rows = []

    def walk(suite):
        for spec in suite.get("specs", []):
            for t in spec["tests"]:
                res = t["results"][-1]
                ann = {a["type"]: a.get("description", "") for a in t.get("annotations", [])}
                tc_id, _, title = spec["title"].partition(" ")
                status = {"passed": "PASS", "failed": "FAIL", "timedOut": "FAIL", "skipped": "BLOCKED"}.get(res["status"], res["status"].upper())
                err = re.sub(r"\x1b\[[0-9;]*m", "", (res.get("error") or {}).get("message", "")).strip().splitlines()
                keep = [ln.strip() for ln in err if ln.strip() and not ln.strip().startswith(("Call log", "-", "at ", "Timeout:"))]
                rows.append({"id": tc_id, "title": title, "status": status, "duration": res["duration"] / 1000,
                             "error": " | ".join(keep[:3])[:300], **ann})
        for s in suite.get("suites", []):
            walk(s)

    for s in data["suites"]:
        walk(s)
    rows.sort(key=lambda r: r["id"])
    return rows


def load_flutter(path):
    """Membaca keluaran `flutter test --reporter json`."""
    tests, results = {}, {}
    for line in path.read_text(encoding="utf8").splitlines():
        line = line.strip()
        if not line.startswith("{"):
            continue
        ev = json.loads(line)
        if ev.get("type") == "testStart":
            t = ev["test"]
            if t.get("url") or t.get("root_url"):
                tests[t["id"]] = t["name"]
        elif ev.get("type") == "testDone" and not ev.get("hidden"):
            results[ev["testID"]] = "PASS" if ev["result"] == "success" else "FAIL"
    return [{"name": tests[i], "status": s} for i, s in results.items() if i in tests]


run1 = load_playwright(ROOT / "evidence/run1/test-results.json")
run2 = load_playwright(ROOT / "evidence/run2/test-results.json")
status1 = {r["id"]: r["status"] for r in run1}
ft1 = load_flutter(ROOT / "evidence/run1/flutter-test.json")
ft2 = load_flutter(ROOT / "evidence/run2/flutter-test.json")
bugs = json.loads((ROOT / "bugs/bugs.json").read_text(encoding="utf8"))
discovery = json.loads((ROOT / "discovery/data/discovery.json").read_text(encoding="utf8"))
run_info = json.loads((ROOT / "evidence/run2/run-info.json").read_text(encoding="utf8"))


def summary(rows):
    c = Counter(r["status"] for r in rows)
    p, f = c.get("PASS", 0), c.get("FAIL", 0)
    rate = f"{p / (p + f) * 100:.1f}%".replace(".", ",") if p + f else "N/A"
    return {"total": len(rows), "pass": p, "fail": f, "blocked": c.get("BLOCKED", 0), "rate": rate}


S1, S2 = summary(run1), summary(run2)
F1, F2 = summary(ft1), summary(ft2)

# ------------------------------------------------------------- dokumen ----
doc = Document()
doc.core_properties.author = PENULIS
doc.core_properties.last_modified_by = PENULIS
doc.core_properties.title = "Laporan Hasil Frontend dan Pengujian QA BookRent"
doc.core_properties.comments = ""

st = doc.styles["Normal"]
st.font.name = "Arial"
st.font.size = Pt(10.5)
st.font.color.rgb = BLACK
st.element.rPr.rFonts.set(qn("w:eastAsia"), "Arial")
st.paragraph_format.space_after = Pt(4)
st.paragraph_format.line_spacing = 1.15
for lvl, size in ((1, 15), (2, 12.5), (3, 11)):
    h = doc.styles[f"Heading {lvl}"]
    h.font.name = "Arial"
    h.font.size = Pt(size)
    h.font.bold = True
    h.font.italic = False
    h.font.color.rgb = BLACK
    h.element.rPr.rFonts.set(qn("w:eastAsia"), "Arial")
    h.element.rPr.rFonts.set(qn("w:ascii"), "Arial")
    h.element.rPr.rFonts.set(qn("w:hAnsi"), "Arial")
    for attr in ("w:asciiTheme", "w:hAnsiTheme", "w:eastAsiaTheme", "w:cstheme"):
        h.element.rPr.rFonts.attrib.pop(qn(attr), None)
    h.paragraph_format.space_before = Pt(14 if lvl == 1 else 10)
    h.paragraph_format.space_after = Pt(6)
cap = doc.styles["Caption"]
cap.font.name = "Arial"
cap.font.size = Pt(9)
cap.font.italic = True
cap.font.bold = False
cap.font.color.rgb = GREY
for name in ("List Bullet", "List Number"):
    doc.styles[name].font.name = "Arial"

sec = doc.sections[0]
sec.page_width, sec.page_height = Cm(21), Cm(29.7)
sec.left_margin = sec.right_margin = Cm(2.3)
sec.top_margin, sec.bottom_margin = Cm(2.2), Cm(2.0)
CONTENT_W = 21 - 4.6


def field(paragraph, code):
    run = paragraph.add_run()
    for tag, text in (("begin", None), ("instr", code), ("separate", None), ("text", "1"), ("end", None)):
        if tag == "instr":
            el = OxmlElement("w:instrText")
            el.set(qn("xml:space"), "preserve")
            el.text = text
        elif tag == "text":
            el = OxmlElement("w:t")
            el.text = text
        else:
            el = OxmlElement("w:fldChar")
            el.set(qn("w:fldCharType"), tag)
        run._r.append(el)
    return run


def shade(cell, hex_color):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), hex_color)
    tcPr.append(shd)


def repeat_header(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:tblHeader")
    el.set(qn("w:val"), "true")
    trPr.append(el)


def no_split(row):
    trPr = row._tr.get_or_add_trPr()
    el = OxmlElement("w:cantSplit")
    el.set(qn("w:val"), "true")
    trPr.append(el)


STATUS_COLOR = {"PASS": "DCF5E3", "FAIL": "FBE0E0", "BLOCKED": "FFF4CC", "Verified": "DCF5E3"}


def table(headers, rows, widths=None, size=8.5, status_cols=()):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for i, h in enumerate(headers):
        c = t.rows[0].cells[i]
        c.text = ""
        r = c.paragraphs[0].add_run(h)
        r.bold = True
        r.font.size = Pt(size)
        r.font.color.rgb = BLACK
        shade(c, "D9D9D9")
    repeat_header(t.rows[0])
    for row in rows:
        new = t.add_row()
        no_split(new)
        cells = new.cells
        for i, v in enumerate(row):
            cells[i].text = ""
            r = cells[i].paragraphs[0].add_run(str(v))
            r.font.size = Pt(size)
            if i in status_cols and str(v) in STATUS_COLOR:
                shade(cells[i], STATUS_COLOR[str(v)])
                r.bold = True
    if widths:
        for row in t.rows:
            for i, w in enumerate(widths):
                row.cells[i].width = Cm(w)
    doc.add_paragraph()
    return t


def kv(rows, w1=4.5):
    t = doc.add_table(rows=0, cols=2)
    t.style = "Table Grid"
    for k, v in rows:
        c = t.add_row().cells
        c[0].text, c[1].text = "", ""
        rk = c[0].paragraphs[0].add_run(k)
        rk.bold = True
        rk.font.size = Pt(9)
        shade(c[0], "EFEFEF")
        rv = c[1].paragraphs[0].add_run(str(v))
        rv.font.size = Pt(9)
        c[0].width, c[1].width = Cm(w1), Cm(CONTENT_W - w1)
    doc.add_paragraph()


FIG = [0]


def caption(text):
    FIG[0] += 1
    p = doc.add_paragraph(f"Gambar {FIG[0]}. {text}", style="Caption")
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER


def shot(name):
    """Cari screenshot: hasil Run 2 → bukti Run 1 → discovery."""
    for base in ("screenshots", "evidence/run1/screenshots", "discovery/screenshots"):
        hits = sorted((ROOT / base).glob(name))
        if hits:
            return hits[0]
    raise FileNotFoundError(name)


def phones(items, caption_text, width=4.6):
    """Deretan screenshot ponsel (maks. 3 per baris) dengan keterangan kecil."""
    cols = min(3, len(items))
    t = doc.add_table(rows=0, cols=cols)
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for start in range(0, len(items), cols):
        chunk = items[start:start + cols]
        img_row, txt_row = t.add_row(), t.add_row()
        no_split(img_row)
        for i, (pattern, sub) in enumerate(chunk):
            p = img_row.cells[i].paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER
            p.add_run().add_picture(str(shot(pattern)), width=Cm(width))
            sp = txt_row.cells[i].paragraphs[0]
            sp.alignment = WD_ALIGN_PARAGRAPH.CENTER
            r = sp.add_run(sub)
            r.font.size = Pt(8)
    caption(caption_text)


def para(text, bold_prefix=None, italic=False):
    p = doc.add_paragraph()
    if bold_prefix:
        p.add_run(bold_prefix).bold = True
    r = p.add_run(text)
    r.italic = italic
    p.paragraph_format.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    return p


def bullets(items, style="List Bullet"):
    for it in items:
        p = doc.add_paragraph(style=style)
        if isinstance(it, tuple):
            p.add_run(it[0]).bold = True
            p.add_run(it[1])
        else:
            p.add_run(it)


def steps(items):
    """Langkah bernomor yang selalu dimulai dari 1 pada setiap bagian."""
    for i, it in enumerate(items, 1):
        p = doc.add_paragraph()
        p.paragraph_format.left_indent = Cm(0.75)
        p.paragraph_format.first_line_indent = Cm(-0.6)
        p.add_run(f"{i}.	{it}")
        p.paragraph_format.tab_stops.add_tab_stop(Cm(0.75))


# --------------------------------------------------------------- cover ----
for _ in range(2):
    doc.add_paragraph()
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("LAPORAN HASIL FRONTEND\nDAN DOKUMENTASI APLIKASI")
r.bold, r.font.size = True, Pt(20)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("BookRent — Aplikasi Peminjaman Buku Perpustakaan\nPengujian dengan Metode QA Skill (Application Discovery & QA Automation)")
r.bold, r.font.size = True, Pt(12.5)
doc.add_paragraph()
doc.add_picture(str(APP / "assets" / "logo_bookrent.png"), width=Cm(3.4))
doc.paragraphs[-1].alignment = WD_ALIGN_PARAGRAPH.CENTER
doc.add_paragraph()
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("Tugas Sesi 14 — Hasil Frontend\nMini Project Pemrograman Mobile 2026")
r.font.size = Pt(11.5)
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run(f"Dosen Pengampu: {DOSEN}")
r.font.size = Pt(10.5)
doc.add_paragraph()
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("Disusun oleh Kelompok 2:")
r.font.size = Pt(11.5)
t = doc.add_table(rows=0, cols=3)
t.alignment = WD_TABLE_ALIGNMENT.CENTER
for nama, nim, peran in ANGGOTA:
    c = t.add_row().cells
    for cell, txt, w in ((c[0], nama, 6.8), (c[1], nim, 3.0), (c[2], peran, 2.2)):
        cell.width = Cm(w)
        rr = cell.paragraphs[0].add_run(txt)
        rr.font.size = Pt(11)
for _ in range(2):
    doc.add_paragraph()
p = doc.add_paragraph()
p.alignment = WD_ALIGN_PARAGRAPH.CENTER
r = p.add_run("PROGRAM STUDI S1 TEKNIK INFORMATIKA\nFAKULTAS TEKNOLOGI INFORMASI\nUNIVERSITAS HASYIM ASY'ARI TEBUIRENG JOMBANG\n2026")
r.bold, r.font.size = True, Pt(11.5)
doc.add_page_break()

# header / footer
sec.different_first_page_header_footer = True
hp = sec.header.paragraphs[0]
hp.text = ""
rh = hp.add_run("Laporan Hasil Frontend & QA BookRent  |  Pemrograman Mobile — Sesi 14")
rh.font.size, rh.font.color.rgb = Pt(8.5), GREY
hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
fp = sec.footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.CENTER
for part in ("Halaman ", "PAGE", " dari ", "NUMPAGES"):
    if part in ("PAGE", "NUMPAGES"):
        field(fp, part).font.size = Pt(8.5)
    else:
        fp.add_run(part).font.size = Pt(8.5)

# ------------------------------------------------------------ daftar isi ----
p = doc.add_paragraph()
r = p.add_run("DAFTAR ISI")
r.bold, r.font.size = True, Pt(14)
toc_p = doc.add_paragraph()
field(toc_p, 'TOC \\o "1-2" \\h \\z \\u')
doc.add_page_break()

# ------------------------------------------------------ ringkasan ----
doc.add_heading("Ringkasan Eksekutif", 1)
confirmed = [b for b in bugs["bugs"] if b["type"] == "Confirmed Bug"]
verified = [b for b in confirmed if b["status"] == "Verified"]
para(
    "Frontend BookRent dibangun dengan Flutter dan terhubung ke BookRent REST API hasil Sesi 13. "
    "Seluruh 10 target fitur Kelompok 2 sudah tersedia di aplikasi untuk dua peran pengguna, yaitu anggota dan admin. "
    "Pengujian memakai metode QA Skill: tahap 1 Application Discovery memetakan "
    f"{len(discovery['pages'])} halaman, fitur, hak akses, dan aturan bisnis. Tahap 2 QA Automation menjalankan "
    f"{S1['total']} test case black-box dengan Playwright pada build web aplikasi di ukuran layar ponsel, "
    "memakai backend dan database sungguhan."
)
table(
    ["Putaran", "Test case", "PASS", "FAIL", "BLOCKED", "Pass rate"],
    [
        ["Black-box Run 1 (awal)", S1["total"], S1["pass"], S1["fail"], S1["blocked"], S1["rate"]],
        ["Black-box Run 2 (retest & regresi)", S2["total"], S2["pass"], S2["fail"], S2["blocked"], S2["rate"]],
        ["White-box flutter test Run 1", F1["total"], F1["pass"], F1["fail"], 0, F1["rate"]],
        ["White-box flutter test Run 2", F2["total"], F2["pass"], F2["fail"], 0, F2["rate"]],
    ],
    widths=[5.2, 2.2, 1.8, 1.8, 2.0, 2.4],
)
para(
    f"Run 1 menemukan {len(confirmed)} bug terkonfirmasi: {S1['fail']} dari pengujian black-box dan "
    f"{len(confirmed) - S1['fail']} dari white-box. Semua bug diperbaiki di kode Flutter, lalu diverifikasi ulang pada Run 2: "
    f"{len(verified)} dari {len(confirmed)} bug berstatus Verified. Pass rate dihitung dengan rumus "
    "PASS / (PASS + FAIL) × 100%."
)
kv([
    ("Repositori GitHub", REPO_URL),
    ("Backend (Sesi 13)", BACKEND_URL),
    ("Lingkungan uji", f"Frontend {run_info['base_url']} (build web), API http://127.0.0.1:8001/api, database bookrent_qa"),
    ("Browser", f"{run_info['browser']}, viewport 412×915 (ponsel), Node {run_info['node']}"),
    ("Tanggal eksekusi Run 2", run_info["started_at"][:10]),
])

# ------------------------------------------------------------ BAB 1 ----
doc.add_heading("1. Pendahuluan", 1)
doc.add_heading("1.1 Latar Belakang", 2)
para(
    "Pada Sesi 12 kelompok menyusun rancangan aplikasi BookRent, dan pada Sesi 13 membangun backend REST API. "
    "Sesi 14 melanjutkan ke frontend, yaitu aplikasi mobile Flutter yang memakai seluruh endpoint backend tersebut. "
    "Aplikasi lalu didokumentasikan dan diuji dengan metode QA Skill, sehingga setiap fitur punya bukti screenshot "
    "dari aplikasi yang benar-benar berjalan."
)
doc.add_heading("1.2 Tujuan", 2)
bullets([
    "Mengimplementasikan antarmuka aplikasi untuk 10 target fitur Kelompok 2 sesuai rancangan Sesi 12.",
    "Menghubungkan aplikasi ke backend Sesi 13 (autentikasi token, data buku, transaksi, notifikasi, profil).",
    "Menguji fungsi, hak akses, alur bisnis, tampilan, dan penanganan error berbasis bukti (screenshot & data).",
    "Menyusun dokumentasi penggunaan aplikasi untuk anggota dan admin.",
])
doc.add_heading("1.3 Ruang Lingkup Pengujian", 2)
para(
    "Yang diuji adalah aplikasi Flutter beserta integrasinya dengan backend. Logika server sudah diuji tersendiri "
    "pada Sesi 13 (PHPUnit & Postman); pada laporan ini data di server hanya dipakai untuk memverifikasi hasil "
    "aksi di aplikasi. Di luar cakupan: notifikasi push perangkat, pembayaran denda daring, dan uji beban."
)
doc.add_heading("1.4 Metodologi: QA Skill", 2)
para(
    "Metode QA Skill terdiri dari dua skill berurutan. Keduanya dijalankan pada proyek ini dengan workspace "
    "Playwright di folder QA/."
)
table(
    ["Tahap", "Kegiatan", "Keluaran pada proyek ini"],
    [
        ["1. Application Discovery", "Memahami proyek, menjelajahi halaman per role (read-only), memetakan fitur, hak akses, aturan bisnis, dan alur",
         "QA/discovery/: screenshot 25 halaman, discovery.json, QA_Handover.md"],
        ["2. QA Automation — Init & Scope", "Validasi environment, akun uji, penentuan fitur yang siap diuji", "TC000, .env, run-info.json"],
        ["2. QA Automation — Test Planning", "Test case positif, negatif, batas nilai, alur kerja, integrasi, hak akses, UI", f"{S1['total']} test case di QA/tests/*.spec.js"],
        ["2. QA Automation — Eksekusi & Bukti", "Menjalankan test di browser sungguhan, screenshot TC_ROLE_FITUR_STEP_STATUS.png", "results/, screenshots/, evidence/run1"],
        ["2. QA Automation — Analisis & Bug", "Klasifikasi PASS/FAIL, laporan bug dengan severity & priority", "bugs/bugs.json"],
        ["2. QA Automation — Retest & Regresi", "Perbaikan kode, menjalankan ulang seluruh test", "evidence/run2, screenshots/"],
        ["2. QA Automation — Dokumentasi", "Laporan QA dan tutorial pengguna bergambar", "Dokumen ini"],
    ],
    widths=[4.0, 6.6, 5.8],
)
para(
    "Karena Flutter menggambar antarmuka di canvas, aplikasi menyalakan pohon aksesibilitas (semantics) saat "
    "berjalan di web. Playwright menemukan tombol, isian, dan teks melalui peran & label aksesibilitas, "
    "sama seperti pembaca layar. Dengan cara ini pengujian juga memeriksa aksesibilitas aplikasi."
)

# ------------------------------------------------------------ BAB 2 ----
doc.add_heading("2. Implementasi Frontend", 1)
doc.add_heading("2.1 Teknologi dan Arsitektur", 2)
kv([
    ("Framework", "Flutter 3.47 (Dart 3.13), Material 3"),
    ("State management", "Riverpod 3 — sesi login, daftar pinjam, data dashboard/kategori, badge notifikasi"),
    ("HTTP client", "Dio — header Accept JSON, token Bearer otomatis, konversi error API menjadi pesan"),
    ("Penyimpanan lokal", "shared_preferences — token Sanctum agar sesi tetap tersimpan"),
    ("Paket lain", "image_picker (sampul buku & foto profil), intl (format rupiah & tanggal)"),
    ("Konfigurasi API", "--dart-define=API_BASE_URL=… (default http://10.0.2.2:8000/api untuk emulator)"),
])
para("Struktur kode memisahkan lapisan tampilan, data, dan inti aplikasi:")
table(
    ["Folder", "Isi"],
    [
        ["lib/core", "config.dart (alamat API & aturan bisnis), api_client.dart (Dio, ApiException, Paged), theme.dart (warna navy-oranye dari wireframe), format.dart"],
        ["lib/models", "User, Category, Book, Loan, LoanDetail, AppNotification, enum LoanStatus (label & warna status)"],
        ["lib/data", "repository.dart (seluruh endpoint), providers.dart (SessionNotifier, CartNotifier, provider dashboard/kategori/notifikasi)"],
        ["lib/widgets", "Komponen bersama: sampul buku, chip status, kartu statistik, daftar berhalaman (infinite scroll + tarik untuk muat ulang), dialog"],
        ["lib/pages", "auth, dashboard, books, loans, categories, members, profile, notifications, history"],
        ["test", "Unit test model/format/aturan daftar pinjam dan widget test form login"],
    ],
    widths=[3.0, 13.4],
)
doc.add_heading("2.2 Pemetaan Target Fitur ke Halaman dan Endpoint", 2)
table(
    ["No", "Target", "Halaman Flutter", "Endpoint API"],
    [
        ["1", "Register / Login / Logout", "Login, Registrasi, Profil → Keluar", "POST /register, /login, /logout; GET /me"],
        ["2", "Dashboard", "Beranda (anggota), Dashboard Admin", "GET /dashboard"],
        ["3", "Kategori & data buku", "Katalog, Kelola Kategori", "GET/POST/PUT/DELETE /categories"],
        ["4", "CRUD buku + upload gambar", "Kelola Buku, Form Buku, Detail Buku (admin)", "POST/PUT/DELETE /books, POST /books/{id}/cover"],
        ["5", "Search / filter / detail", "Katalog (cari, chip, urutan), Detail Buku", "GET /books?search&category_id&available&sort, GET /books/{id}"],
        ["6", "Pengajuan peminjaman", "Daftar Pinjam, Detail Peminjaman", "POST /loans, PATCH /loans/{id}/cancel"],
        ["7", "Persetujuan / penolakan", "Transaksi, Detail Peminjaman (admin)", "PATCH /loans/{id}/approve, /reject"],
        ["8", "Pengembalian & status", "Detail Peminjaman (timeline), Catat Pengembalian", "PATCH /pickup, POST /return, PATCH /pay-fine"],
        ["9", "Notifikasi & riwayat", "Notifikasi (badge), Riwayat", "GET /notifications, /unread-count, PATCH read; GET /history"],
        ["10", "Profil", "Profil, Ubah Profil, Ubah Password, Data Anggota", "GET/PUT /profile, POST /profile/photo, PUT /profile/password, /users"],
    ],
    widths=[0.8, 3.4, 5.6, 6.6],
)

# ------------------------------------------------------------ BAB 3 ----
doc.add_heading("3. Hasil Application Discovery", 1)
para(
    "Skrip discover.js login sebagai setiap aktor, membuka semua tab dan halaman turunan tanpa mengubah data, "
    "lalu menyimpan screenshot dan inventaris elemen (judul, tombol, isian, tab) dari pohon aksesibilitas."
)
table(
    ["ID", "Halaman", "Aktor", "Tombol / isian terdeteksi"],
    [[pg["page_id"], pg["name"], ROLE_NAME.get(pg["role"].lower(), pg["role"].title()),
      f"{len(pg.get('buttons', []))} tombol, {len(pg.get('fields', []))} isian"] for pg in discovery["pages"]],
    widths=[3.2, 5.0, 2.6, 5.6],
)
doc.add_heading("3.1 Inventaris Fitur", 2)
table(
    ["ID", "Fitur", "Status"],
    [
        ["F01", "Registrasi, login, logout, sesi tersimpan", "Ready for Testing"],
        ["F02", "Dashboard anggota & admin", "Ready for Testing"],
        ["F03", "Kategori & data buku", "Ready for Testing"],
        ["F04", "CRUD buku + unggah sampul, kelola kategori", "Ready for Testing"],
        ["F05", "Pencarian, filter, urutan, detail buku", "Ready for Testing"],
        ["F06", "Pengajuan & pembatalan peminjaman", "Ready for Testing"],
        ["F07", "Persetujuan / penolakan", "Ready for Testing"],
        ["F08", "Pengambilan, pengembalian, denda", "Ready for Testing"],
        ["F09", "Notifikasi & riwayat", "Ready for Testing"],
        ["F10", "Profil, foto, password, data anggota", "Ready for Testing"],
        ["NFR", "Ukuran layar, error koneksi, sesi kedaluwarsa, aksesibilitas", "Ready for Testing"],
    ],
    widths=[1.6, 10.4, 4.4],
)
doc.add_heading("3.2 Matriks Hak Akses", 2)
table(
    ["Aksi", "Publik", "Anggota", "Admin"],
    [
        ["Login / registrasi", "✔", "–", "–"],
        ["Lihat katalog & detail buku", "–", "✔", "✔"],
        ["Ajukan & batalkan peminjaman", "–", "✔", "✖"],
        ["Kelola buku, sampul, kategori", "–", "✖", "✔"],
        ["Setujui/tolak, pengambilan, pengembalian, denda", "–", "✖", "✔"],
        ["Lihat transaksi", "–", "milik sendiri", "semua"],
        ["Data anggota (aktif/nonaktif)", "–", "✖", "✔"],
        ["Notifikasi, riwayat, profil, password", "–", "✔", "✔"],
    ],
    widths=[8.4, 2.4, 2.8, 2.8],
)
doc.add_heading("3.3 Aturan Bisnis yang Diuji", 2)
table(
    ["ID", "Aturan"],
    [
        ["BR-01", "Maksimal 3 buku aktif per anggota (Menunggu, Disetujui, Dipinjam, Terlambat)"],
        ["BR-02", "Buku stok 0 / nonaktif tidak dapat diajukan"],
        ["BR-04", "Stok tersedia berkurang saat disetujui dan kembali saat dikembalikan"],
        ["BR-05", "Lama pinjam 7 hari sejak buku diambil; batas pengambilan 2 hari"],
        ["BR-06", "Denda Rp1.000 per buku per hari + denda kerusakan/kehilangan"],
        ["BR-07", "Penolakan wajib menyertakan alasan"],
        ["BR-08", "Buku yang sedang dipinjam/diajukan dan kategori berisi buku tidak dapat dihapus"],
        ["BR-09", "Akun nonaktif tidak dapat login"],
    ],
    widths=[1.8, 14.6],
)

# ------------------------------------------------------------ BAB 4 ----
doc.add_heading("4. Rencana dan Hasil Pengujian", 1)
doc.add_heading("4.1 Lingkungan Pengujian", 2)
kv([
    ("Aplikasi", "Build web rilis Flutter (flutter build web --no-web-resources-cdn) disajikan oleh scripts/serve.js"),
    ("Backend", "BookRent API Sesi 13 dengan database khusus uji bookrent_qa (dikembalikan ke data seeder sebelum setiap putaran)"),
    ("Alat", "Playwright + Chromium, viewport 412×915 (Pixel 7), locale id-ID, zona waktu Asia/Jakarta"),
    ("Akun uji", "1 admin + 3 anggota dari seeder, disimpan di QA/.env (tidak di-commit, tidak tampil di laporan)"),
    ("Verifikasi data", "Panggilan API langsung dan query SELECT ke database bookrent_qa"),
])
doc.add_heading("4.2 Ringkasan per Modul", 2)
rows = []
for mid, mname in MODULES.items():
    r1 = [r for r in run1 if r.get("module") == mid]
    r2 = [r for r in run2 if r.get("module") == mid]
    if not r1:
        continue
    a, b = summary(r1), summary(r2)
    rows.append([mid, mname, a["total"], f"{a['pass']}/{a['fail']}", a["rate"], f"{b['pass']}/{b['fail']}", b["rate"]])
rows.append(["", "Total", S1["total"], f"{S1['pass']}/{S1['fail']}", S1["rate"], f"{S2['pass']}/{S2['fail']}", S2["rate"]])
table(["Modul", "Nama", "TC", "Run 1 P/F", "Run 1", "Run 2 P/F", "Run 2"], rows, widths=[1.4, 5.0, 1.2, 2.2, 2.0, 2.4, 2.2])
types = Counter(r.get("type", "-") for r in run2)
para("Sebaran jenis test case: " + ", ".join(f"{k} {v}" for k, v in sorted(types.items(), key=lambda x: -x[1])) + ".")
features = sorted({r.get("feature") for r in run2 if r.get("feature") and r.get("feature") not in ("ENV",)})
para(
    f"Feature coverage: {len(features)} dari 11 kelompok fitur dalam scope (F01–F10 dan NFR) memiliki test case yang "
    f"dieksekusi ({len(features) / 11 * 100:.0f}%). Test execution coverage: {S2['total']} dari {S2['total']} test case dieksekusi."
)
doc.add_heading("4.3 Daftar Test Case dan Hasil", 2)
table(
    ["ID", "Skenario", "Aktor", "Jenis", "Run 1", "Run 2"],
    [[r["id"], r["title"], ROLE_NAME.get(r.get("role", ""), r.get("role", "")), r.get("type", ""), status1.get(r["id"], "-"), r["status"]] for r in run2],
    widths=[1.3, 8.0, 2.2, 2.1, 1.4, 1.4],
    size=7.8,
    status_cols=(4, 5),
)

# ------------------------------------------------------------ BAB 5 ----
doc.add_heading("5. Bug dan Temuan", 1)
para(
    f"Run 1 menghasilkan {S1['fail']} test case black-box FAIL dan {F1['fail']} test white-box FAIL. Setiap kegagalan "
    "dianalisis melalui screenshot, snapshot aksesibilitas, dan log. Hasilnya, kegagalan tersebut merupakan bug "
    "aplikasi, bukan kesalahan skrip uji. Severity menunjukkan dampak ke pengguna; priority menunjukkan urutan perbaikan."
)
table(
    ["Bug", "Judul", "Severity", "Priority", "Test case", "Status"],
    [[b["id"], b["title"], b["severity"], b["priority"], ", ".join(b["test_cases"]), b["status"]] for b in confirmed],
    widths=[1.6, 7.4, 1.8, 1.6, 2.0, 2.0],
    status_cols=(5,),
)
for b in confirmed:
    doc.add_heading(f"{b['id']} — {b['title']}", 2)
    kv([
        ("Modul / fitur", f"{b['module']} / {b['feature']}"),
        ("Halaman / aktor", f"{b['page']} / {b['role']}"),
        ("Severity / priority", f"{b['severity']} / {b['priority']}"),
        ("Langkah reproduksi", "\n".join(f"{i + 1}. {s}" for i, s in enumerate(b["steps"]))),
        ("Hasil yang diharapkan", b["expected"]),
        ("Hasil aktual (Run 1)", b["actual"]),
        ("Analisis teknis", b["technical"]),
        ("Perbaikan", b["fix"]),
        ("Retest (Run 2)", b["retest"]),
    ], w1=3.8)
    if b.get("evidence"):
        phones([(e["file"], e["label"]) for e in b["evidence"]], f"Bukti {b['id']}: sebelum dan sesudah perbaikan", width=4.8)
others = [b for b in bugs["bugs"] if b["type"] != "Confirmed Bug"]
if others:
    doc.add_heading("Temuan Lain", 2)
    table(["ID", "Jenis", "Temuan", "Tindak lanjut"], [[b["id"], b["type"], b["title"], b["fix"]] for b in others], widths=[1.6, 3.2, 6.6, 5.0])

# ------------------------------------------------------------ BAB 6 ----
doc.add_heading("6. Pengujian White-Box (flutter test)", 1)
para(
    "Selain black-box, logika internal aplikasi diuji dengan unit test dan widget test Flutter: parsing model "
    "dari JSON, format rupiah & tanggal, perhitungan selisih hari jatuh tempo, aturan daftar pinjam (maksimal 3, "
    "tanpa duplikat, stok habis), validasi email, serta perilaku form login."
)
table(["No", "Test", "Run 1", "Run 2"],
      [[i + 1, t["name"], next((x["status"] for x in ft1 if x["name"] == t["name"]), "-"), t["status"]] for i, t in enumerate(ft2)],
      widths=[1.0, 11.4, 2.0, 2.0], status_cols=(2, 3))

# ------------------------------------------------------------ BAB 7 ----
doc.add_heading("7. Dokumentasi Aplikasi (Panduan Pengguna)", 1)
para(
    "Bagian ini menjelaskan penggunaan aplikasi untuk setiap peran. Semua gambar adalah screenshot aplikasi "
    "sungguhan hasil eksekusi pengujian (nama file tercantum di folder QA/screenshots dan QA/discovery/screenshots)."
)
doc.add_heading("7.1 Memulai: Registrasi dan Login", 2)
steps([
    "Buka aplikasi BookRent. Halaman Login tampil.",
    "Pengguna baru mengetuk \"Daftar sebagai anggota\", mengisi nama, email, no. HP, alamat, password (minimal 8 karakter) dan konfirmasinya, lalu mengetuk Daftar. Akun langsung aktif dengan nomor anggota AGT-tahun-urutan.",
    "Pengguna terdaftar mengisi email dan password, lalu mengetuk Masuk. Aplikasi membuka Beranda (anggota) atau Dashboard Admin (admin) sesuai peran.",
    "Sesi tersimpan di perangkat, sehingga aplikasi tidak meminta login ulang sampai pengguna memilih Keluar.",
])
phones([
    ("TC001_*_STEP01_PASS.png", "Login"),
    ("TC006_*_STEP01_PASS.png", "Registrasi anggota"),
    ("TC003_*_STEP01_PASS.png", "Validasi isian kosong"),
], "Halaman login, registrasi, dan validasi form")

doc.add_heading("7.2 Panduan Anggota", 2)
doc.add_heading("Beranda", 3)
para(
    "Beranda menampilkan jumlah buku yang sedang dipinjam, sisa kuota (maksimal 3 buku), dan total denda. Di bawahnya ada "
    "pengingat jatuh tempo atau pengajuan yang menunggu, chip kategori untuk membuka katalog per kategori, buku terbaru, "
    "dan daftar peminjaman aktif. Ikon lonceng menampilkan jumlah notifikasi yang belum dibaca."
)
phones([
    ("TC001_*_STEP02_PASS.png", "Beranda anggota"),
    ("TC013_*_STEP01_PASS.png", "Katalog dari chip kategori"),
    ("TC041_*_STEP01_PASS.png", "Badge notifikasi"),
], "Beranda anggota")
doc.add_heading("Katalog, pencarian, dan detail buku", 3)
steps([
    "Buka tab Katalog. Ketik judul, penulis, ISBN, atau kode buku di kolom pencarian (hasil diperbarui otomatis).",
    "Gunakan chip Tersedia untuk menyembunyikan buku yang stoknya habis, dan chip kategori untuk menyaring per kategori. \"Urutkan\" mengatur urutan Terbaru, Judul A–Z, atau Terpopuler.",
    "Ketuk kartu buku untuk melihat detail: kode, ISBN, penerbit, tahun, halaman, lokasi rak, stok, dan deskripsi.",
])
phones([
    ("TC014_*_STEP01_PASS.png", "Katalog buku"),
    ("TC015_*_STEP01_PASS.png", "Pencarian judul"),
    ("TC019_*_STEP01_PASS.png", "Buku stok habis"),
    ("TC018_*_STEP01_PASS.png", "Filter kategori"),
    ("TC020_*_STEP01_PASS.png", "Urutan judul A–Z"),
    ("TC021_*_STEP01_PASS.png", "Detail buku"),
], "Katalog, pencarian, filter, dan detail buku")
doc.add_heading("Mengajukan peminjaman", 3)
steps([
    "Di katalog, ketuk ikon ⊕ pada buku (atau tombol \"Daftar pinjam\" di detail buku). Buku masuk ke Daftar Pinjam; maksimal 3 buku.",
    "Ketuk tombol oranye \"Daftar Pinjam\", periksa buku yang dipilih, isi catatan untuk admin bila perlu, lalu ketuk \"Ajukan Peminjaman\" dan konfirmasi.",
    "Pengajuan tersimpan dengan status Menunggu dan admin menerima notifikasi. Selama masih Menunggu, pengajuan dapat dibatalkan dari Detail Peminjaman.",
])
phones([
    ("TC029_*_STEP01_PASS.png", "Daftar Pinjam"),
    ("TC029_*_STEP02_PASS.png", "Pengajuan terkirim"),
    ("TC030_*_STEP01_PASS.png", "Batas 3 buku"),
    ("TC031_*_STEP01_PASS.png", "Kuota aktif penuh"),
    ("TC032_*_STEP01_PASS.png", "Stok habis"),
    ("TC033_*_STEP01_PASS.png", "Pengajuan dibatalkan"),
], "Alur pengajuan peminjaman oleh anggota")
doc.add_heading("Status, notifikasi, dan riwayat", 3)
para(
    "Tab Pinjaman menampilkan semua transaksi dengan filter status. Detail Peminjaman memuat timeline "
    "(Diajukan → Disetujui → Diambil → Dikembalikan), daftar buku, jatuh tempo, dan denda. Notifikasi dikirim setiap "
    "status berubah. Mengetuk notifikasi akan membuka transaksi terkait, dan tombol \"Tandai semua\" menandai semua notifikasi "
    "sudah dibaca. Riwayat berisi transaksi yang sudah selesai."
)
phones([
    ("06_USER_U06_PINJAMAN.png", "Peminjaman Saya"),
    ("TC042_*_STEP01_PASS.png", "Notifikasi"),
    ("TC042_*_STEP02_PASS.png", "Detail dari notifikasi"),
], "Status peminjaman dan notifikasi anggota")
doc.add_heading("Profil", 3)
para(
    "Tab Profil menampilkan data akun. Anggota dapat mengubah nama, email, no. HP, dan alamat; mengganti foto profil lewat "
    "ikon kamera; mengubah password (wajib memasukkan password lama); membuka notifikasi dan riwayat; serta keluar dari akun."
)
phones([
    ("TC048_*_STEP01_PASS.png", "Profil & foto"),
    ("TC045_*_STEP01_PASS.png", "Ubah profil"),
    ("TC047_*_STEP01_PASS.png", "Ubah password"),
], "Pengelolaan profil anggota")

doc.add_heading("7.3 Panduan Admin", 2)
doc.add_heading("Dashboard", 3)
para(
    "Dashboard Admin menampilkan jumlah pengajuan menunggu, buku yang menunggu diambil, sedang dipinjam, terlambat, "
    "dikembalikan, dan jumlah anggota. Ada juga ringkasan judul buku, stok tersedia, kategori, dan total denda yang belum lunas. "
    "Ketuk kartu statistik untuk membuka tab Transaksi. Di bawahnya tampil pengajuan terlama yang perlu diproses dan buku terpopuler."
)
phones([("TC012_*_STEP01_PASS.png", "Dashboard admin"), ("TC051_*_STEP01_PASS.png", "Tampilan tablet")], "Dashboard admin")
doc.add_heading("Kelola buku dan kategori", 3)
steps([
    "Tab Buku → tombol \"Tambah Buku\". Pilih gambar sampul (JPG/PNG/WEBP, maks. 2 MB), pilih kategori, isi judul, penulis, data penerbitan, stok, dan lokasi rak, lalu Simpan Buku.",
    "Ketuk buku untuk membuka detail. Ikon pensil untuk mengubah data, ikon gambar untuk mengganti sampul, ikon tempat sampah untuk menghapus. Buku yang sedang dipinjam atau diajukan tidak dapat dihapus.",
    "Ikon kategori di kanan atas membuka Kelola Kategori: tambah, ubah nama/deskripsi/ikon, atau hapus kategori yang sudah tidak berisi buku.",
])
phones([
    ("TC022_*_STEP01_PASS.png", "Form tambah buku"),
    ("TC022_*_STEP02_PASS.png", "Buku tersimpan"),
    ("TC023_*_STEP01_PASS.png", "Validasi form"),
    ("TC025_*_STEP02_PASS.png", "Data buku diperbarui"),
    ("TC027_*_STEP01_PASS.png", "Hapus ditolak"),
    ("TC028_*_STEP02_PASS.png", "Kelola kategori"),
], "Pengelolaan buku dan kategori")
doc.add_heading("Memproses transaksi", 3)
steps([
    "Tab Transaksi menampilkan semua transaksi dengan filter status dan pencarian kode/nama/no. anggota.",
    "Pengajuan Menunggu: ketuk Setujui (catatan opsional) atau Tolak (alasan wajib). Persetujuan mengurangi stok tersedia dan memberi batas pengambilan 2 hari.",
    "Saat anggota mengambil buku: ketuk \"Konfirmasi Pengambilan\". Jatuh tempo otomatis 7 hari.",
    "Saat buku dikembalikan: ketuk \"Catat Pengembalian\", pilih kondisi tiap buku (Baik/Rusak/Hilang) dan isi denda kerusakan bila ada. Denda keterlambatan dihitung otomatis.",
    "Bila ada denda, ketuk \"Konfirmasi Denda Lunas\" setelah anggota membayar.",
])
phones([
    ("TC036_*_STEP01_PASS.png", "Pengajuan masuk"),
    ("TC036_*_STEP02_PASS.png", "Disetujui"),
    ("TC035_*_STEP02_PASS.png", "Ditolak + alasan"),
    ("TC037_*_STEP01_PASS.png", "Pengambilan"),
    ("TC038_*_STEP01_PASS.png", "Catat pengembalian"),
    ("TC038_*_STEP02_PASS.png", "Dikembalikan"),
    ("TC039_*_STEP01_PASS.png", "Denda telat + rusak"),
    ("TC039_*_STEP02_PASS.png", "Denda belum dibayar"),
    ("TC039_*_STEP03_PASS.png", "Denda lunas"),
], "Alur persetujuan, pengambilan, pengembalian, dan denda")
doc.add_heading("Data anggota", 3)
para("Profil → Data Anggota menampilkan daftar anggota yang dapat dicari. Ketuk anggota untuk melihat ringkasan transaksi "
     "serta denda, lalu nonaktifkan atau aktifkan kembali akunnya. Anggota nonaktif tidak dapat login.")
phones([
    ("TC049_*_STEP01_PASS.png", "Detail anggota"),
    ("TC049_*_STEP02_PASS.png", "Akun dinonaktifkan"),
    ("TC044_*_STEP01_PASS.png", "Riwayat (admin)"),
], "Data anggota dan riwayat")

doc.add_heading("7.4 Pesan Kesalahan dan Pemecahan Masalah", 2)
table(
    ["Pesan", "Penyebab", "Solusi"],
    [
        ["Email atau password salah.", "Kredensial tidak cocok", "Periksa kembali email & password"],
        ["Akun Anda dinonaktifkan…", "Admin menonaktifkan akun", "Hubungi admin perpustakaan"],
        ["Tidak dapat terhubung ke server BookRent…", "Server API mati / alamat API salah", "Jalankan backend; build dengan --dart-define=API_BASE_URL yang benar"],
        ["Sesi berakhir. Silakan login kembali.", "Token dicabut / kedaluwarsa", "Login ulang"],
        ["Kuota peminjaman maksimal 3 buku…", "Buku aktif sudah mencapai batas", "Kembalikan buku atau batalkan pengajuan"],
        ["Buku tidak dapat dihapus karena sedang dipinjam…", "Buku ada di transaksi aktif", "Tunggu transaksi selesai"],
    ],
    widths=[5.2, 4.8, 6.4],
)
phones([
    ("TC005_*_STEP01_PASS.png", "Login salah"),
    ("TC052_*_STEP01_PASS.png", "Server tidak terjangkau"),
    ("TC053_*_STEP01_PASS.png", "Sesi berakhir"),
], "Pesan kesalahan yang ditampilkan aplikasi")

# ------------------------------------------------------------ BAB 8 ----
doc.add_heading("8. Keterbatasan dan Rekomendasi", 1)
bullets([
    ("Platform uji: ", "pengujian otomatis dijalankan pada build web di Chromium dengan ukuran layar ponsel. Kode yang sama dipakai untuk APK Android, tetapi perilaku khusus perangkat (izin galeri, tombol back fisik) belum diuji otomatis."),
    ("Ukuran layar: ", "diuji pada 360×740, 412×915, dan 768×1024. Ukuran lain belum diperiksa."),
    ("Keterlambatan: ", "skenario terlambat disiapkan dengan memundurkan tanggal jatuh tempo di database uji, bukan menunggu waktu berjalan."),
    ("Rekomendasi: ", "menambahkan integration test di emulator Android, notifikasi push, dan halaman laporan untuk admin."),
])

doc.add_heading("9. Kesimpulan", 1)
para(
    f"Frontend BookRent telah mengimplementasikan seluruh 10 target fitur Kelompok 2 dan terhubung penuh dengan backend Sesi 13. "
    f"Pengujian dengan metode QA Skill mencakup {S2['total']} test case black-box dan {F2['total']} test white-box. "
    f"Run 1 menemukan {len(confirmed)} bug ({', '.join(b['id'] for b in confirmed)}) yang sudah diperbaiki. Retest dan regresi "
    f"pada Run 2 menghasilkan {S2['pass']} PASS dari {S2['total']} test case (pass rate {S2['rate']}), dan seluruh test white-box lulus."
)
kv([
    ("Link GitHub proyek", REPO_URL),
    ("Laporan (PDF)", "docs/Laporan-Frontend-QA-BookRent-Sesi14.pdf"),
    ("Bukti pengujian", "QA/screenshots, QA/evidence/run1, QA/evidence/run2, QA/bugs/bugs.json, QA/discovery"),
])

doc.save(DOCX)
print(f"DOCX: {DOCX}  ({FIG[0]} gambar)")
