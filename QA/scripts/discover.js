#!/usr/bin/env node
// Tahap 1 — Application Discovery (read-only).
// Login per role, buka setiap tab & halaman turunan yang dapat dijangkau tanpa
// mengubah data, lalu simpan screenshot dan inventaris elemen (judul, tombol,
// isian, tab) dari pohon semantics Flutter ke discovery/.
//   node scripts/discover.js
const fs = require('fs');
const path = require('path');
const { chromium } = require('@playwright/test');
const { ROOT, BASE_URL, VIEWPORT, credentials } = require('../lib/env');

const OUT = path.join(ROOT, 'discovery');
const SHOTS = path.join(OUT, 'screenshots');
fs.mkdirSync(SHOTS, { recursive: true });
fs.mkdirSync(path.join(OUT, 'data'), { recursive: true });

/** Ambil inventaris elemen yang terlihat dari pohon semantics. */
async function inventory(page) {
  return page.evaluate(() => {
    const host = document.querySelector('flt-semantics-host');
    if (!host) return {};
    const txt = (el) => (el.getAttribute('aria-label') || el.textContent || '').replace(/\s+/g, ' ').trim();
    const uniq = (a) => [...new Set(a.filter(Boolean))];
    return {
      headings: uniq([...host.querySelectorAll('h1,h2,h3')].map(txt)),
      buttons: uniq([...host.querySelectorAll('[role=button]')].map(txt)),
      fields: uniq([...host.querySelectorAll('input,textarea')].map((e) => e.getAttribute('aria-label'))),
      tabs: uniq([...host.querySelectorAll('[role=tab]')].map(txt)),
      texts: uniq([...host.querySelectorAll('flt-semantics > span')].map(txt)).slice(0, 60),
    };
  });
}

(async () => {
  const browser = await chromium.launch();
  const pages = [];
  let n = 0;

  async function capture(page, role, id, name) {
    await page.waitForTimeout(1500);
    n += 1;
    const file = `${String(n).padStart(2, '0')}_${role}_${id}.png`;
    // isian password digambar Flutter sebagai titik, jadi tidak perlu di-mask
    await page.screenshot({ path: path.join(SHOTS, file) });
    pages.push({ page_id: id, role, name, file: `screenshots/${file}`, ...(await inventory(page)) });
    console.log(`[discovery] ${role.padEnd(6)} ${id.padEnd(22)} ${name}`);
  }

  const back = async (page) => {
    await page.getByRole('button', { name: /Kembali|Back/ }).first().click();
    await page.waitForTimeout(600);
  };
  // kartu yang dapat diketuk: role button, atau group bila berisi tombol lain
  const card = (page, name) => page.getByRole('button', { name }).or(page.getByRole('group', { name })).first();
  const tab = async (page, name) => {
    await page.getByRole('tab', { name }).click();
    await page.mouse.move(5, 300);
    await page.waitForTimeout(800);
  };

  // ---------- Publik ----------
  {
    const page = await browser.newPage({ viewport: VIEWPORT, deviceScaleFactor: 2 });
    await page.goto(BASE_URL);
    await page.getByRole('button', { name: 'Masuk', exact: true }).waitFor({ timeout: 30_000 });
    await capture(page, 'PUBLIC', 'P01_LOGIN', 'Login');
    await page.getByRole('button', { name: 'Daftar sebagai anggota' }).click();
    await capture(page, 'PUBLIC', 'P02_REGISTER', 'Registrasi anggota');
    await page.close();
  }

  // ---------- Per role ----------
  for (const role of ['user', 'admin']) {
    const R = role.toUpperCase();
    const { user, pass } = credentials(role);
    const page = await browser.newPage({ viewport: VIEWPORT, deviceScaleFactor: 2 });
    await page.goto(BASE_URL);
    const email = page.getByRole('textbox', { name: 'Email' });
    await email.waitFor({ timeout: 30_000 });
    await email.click();
    await email.pressSequentially(user);
    const pw = page.getByRole('textbox', { name: 'Password' });
    await pw.click();
    await pw.pressSequentially(pass);
    await page.getByRole('button', { name: 'Masuk', exact: true }).click();
    await page.getByRole('tab').first().waitFor({ timeout: 30_000 });

    const tabs = role === 'admin' ? ['Dashboard', 'Buku', 'Transaksi', 'Profil'] : ['Beranda', 'Katalog', 'Pinjaman', 'Profil'];
    await capture(page, R, `${R[0]}01_${tabs[0].toUpperCase()}`, tabs[0]);

    await tab(page, tabs[1]);
    await capture(page, R, `${R[0]}02_${tabs[1].toUpperCase()}`, role === 'admin' ? 'Kelola Buku' : 'Katalog Buku');
    await card(page, /^Laskar Pelangi/).click({ position: { x: 160, y: 24 } });
    await capture(page, R, `${R[0]}03_DETAIL_BUKU`, 'Detail Buku');
    await back(page);
    if (role === 'admin') {
      await page.getByRole('button', { name: 'Kelola kategori' }).click();
      await capture(page, R, 'A04_KATEGORI', 'Kelola Kategori');
      await back(page);
      await page.getByRole('button', { name: 'Tambah Buku' }).click();
      await capture(page, R, 'A05_FORM_BUKU', 'Form Tambah Buku');
      await back(page);
    }

    await tab(page, tabs[2]);
    await capture(page, R, `${R[0]}06_${tabs[2].toUpperCase()}`, role === 'admin' ? 'Transaksi Peminjaman' : 'Peminjaman Saya');
    const firstLoan = card(page, /^BR-\d{8}-\d{4}/);
    if (await firstLoan.count()) {
      await firstLoan.click();
      await capture(page, R, `${R[0]}07_DETAIL_PINJAM`, 'Detail Peminjaman');
      await back(page);
    }
    await page.getByRole('button', { name: 'Riwayat' }).click();
    await capture(page, R, `${R[0]}08_RIWAYAT`, 'Riwayat Peminjaman');
    await back(page);
    await page.getByRole('button', { name: 'Notifikasi' }).first().click();
    await capture(page, R, `${R[0]}09_NOTIFIKASI`, 'Notifikasi');
    await back(page);

    await tab(page, 'Profil');
    await capture(page, R, `${R[0]}10_PROFIL`, 'Profil');
    await page.getByRole('button', { name: 'Ubah Profil' }).click();
    await capture(page, R, `${R[0]}11_UBAH_PROFIL`, 'Ubah Profil');
    await back(page);
    await page.getByRole('button', { name: 'Ubah Password' }).click();
    await capture(page, R, `${R[0]}12_UBAH_PASSWORD`, 'Ubah Password');
    await back(page);
    if (role === 'admin') {
      await page.getByRole('button', { name: 'Data Anggota' }).click();
      await capture(page, R, 'A13_ANGGOTA', 'Data Anggota');
      await back(page);
    }
    await page.close();
  }

  await browser.close();
  fs.writeFileSync(path.join(OUT, 'data', 'discovery.json'), JSON.stringify({
    generated_at: new Date().toISOString(),
    base_url: BASE_URL,
    viewport: VIEWPORT,
    pages,
  }, null, 2));
  console.log(`[discovery] ${pages.length} halaman tercatat → discovery/data/discovery.json`);
})();
