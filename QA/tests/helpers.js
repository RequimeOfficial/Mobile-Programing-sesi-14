// Helper khusus BookRent (Flutter web).
// Flutter menggambar UI di canvas; elemen yang dapat diuji berasal dari pohon
// semantics (aria-label / role) yang dinyalakan aplikasi saat berjalan di web.
const { execFileSync } = require('child_process');
const { expect } = require('@playwright/test');
const { credentials, env } = require('../lib/env');

const API_URL = env('API_URL', 'http://127.0.0.1:8001/api').replace(/\/$/, '');

/** Buka aplikasi dan tunggu Flutter selesai dimuat. */
async function openApp(page, path = '/') {
  await page.goto(path);
  await page.locator('flt-semantics-host, flt-glass-pane').first().waitFor({ state: 'attached', timeout: 30_000 });
  await page.waitForTimeout(400);
}

/** Isian teks berdasarkan label (labelText/hintText Flutter). */
function field(page, label) {
  return page.getByRole('textbox', { name: label, exact: false }).first();
}

/** Ketik ke isian Flutter: klik untuk fokus, kosongkan, lalu ketik. */
async function typeInto(page, label, value) {
  const f = field(page, label);
  const text = value == null ? '' : String(value);
  for (let attempt = 0; attempt < 3; attempt++) {
    await f.click();
    await page.waitForTimeout(150); // beri waktu Flutter memasang fokus editing
    await f.fill('');
    if (text) await f.pressSequentially(text, { delay: 10 });
    await page.waitForTimeout(100);
    if ((await f.inputValue().catch(() => text)) === text) return;
  }
  throw new Error(`Gagal mengetik ke isian "${label}"`);
}

function button(page, name, exact = false) {
  return page.getByRole('button', { name, exact }).first();
}

async function tap(page, name, exact = false) {
  await button(page, name, exact).click();
  await page.waitForTimeout(350);
}

/** Tunggu sebuah teks muncul di layar (berasal dari semantics). */
async function seeText(page, text, timeout = 15_000) {
  // teks biasa, atau label grup (judul seksi yang memiliki tombol)
  await expect(page.getByText(text, { exact: false }).or(page.getByLabel(text, { exact: false })).first()).toBeVisible({ timeout });
}

async function notSeeText(page, text, timeout = 5_000) {
  await expect(page.getByText(text, { exact: false })).toHaveCount(0, { timeout });
}

/** Login lewat form memakai akun uji dari .env (password tidak pernah ditulis di kode). */
async function login(page, role) {
  const { user, pass } = credentials(role);
  await loginWith(page, user, pass);
  await expect(page.getByRole('tab', { name: role === 'admin' ? /Dashboard/ : /Beranda/ }).first()).toBeVisible({ timeout: 20_000 });
}

async function loginWith(page, email, password) {
  await openApp(page);
  await expect(button(page, 'Masuk', true)).toBeVisible({ timeout: 20_000 });
  await typeInto(page, 'Email', email);
  await typeInto(page, 'Password', password);
  await tap(page, 'Masuk', true);
}

/** Pindah tab navigasi bawah. */
async function goTab(page, name) {
  await page.getByRole('tab', { name: new RegExp(name) }).first().click();
  await page.mouse.move(5, 400); // sembunyikan tooltip tab agar screenshot bersih
  await page.waitForTimeout(900);
}

/** Logout lewat tab Profil → Keluar → konfirmasi. */
async function logout(page) {
  await goTab(page, 'Profil');
  await tap(page, 'Keluar');
  await dialogTap(page, 'Keluar');
  await expect(button(page, 'Masuk', true)).toBeVisible({ timeout: 15_000 });
}

// ------------------------- Verifikasi data (API & DB) -------------------------

/** Panggil API langsung (untuk verifikasi data & menyiapkan kondisi uji). */
async function api(method, path, { token, body } = {}) {
  const res = await fetch(API_URL + path, {
    method,
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
}

async function apiToken(role) {
  const { user, pass } = credentials(role);
  const { json } = await api('POST', '/login', { body: { email: user, password: pass, device_name: 'qa' } });
  return json.data.token;
}

const dbAvailable = () => !!env('MYSQL_CLI');

/** Jalankan query SELECT (read-only) dan kembalikan nilai sel pertama. */
function dbScalar(sql) {
  const args = ['-h', env('DB_HOST', '127.0.0.1'), '-u', env('DB_USERNAME', 'root'), '-N', '-B', '-e', sql, env('DB_DATABASE', 'bookrent_qa')];
  const pass = env('DB_PASSWORD');
  if (pass) args.unshift(`-p${pass}`);
  return execFileSync(env('MYSQL_CLI'), args, { encoding: 'utf8' }).trim().split('\n')[0];
}

/**
 * Menyiapkan kondisi uji langsung di database QA (mis. memundurkan jatuh tempo
 * untuk skenario keterlambatan). Hanya untuk database *_qa.
 */
function dbExec(sql) {
  const db = env('DB_DATABASE', 'bookrent_qa');
  if (!/_qa$/.test(db)) throw new Error('dbExec hanya untuk database QA');
  const args = ['-h', env('DB_HOST', '127.0.0.1'), '-u', env('DB_USERNAME', 'root'), '-e', sql, db];
  const pass = env('DB_PASSWORD');
  if (pass) args.unshift(`-p${pass}`);
  execFileSync(env('MYSQL_CLI'), args, { encoding: 'utf8' });
}

/** Kartu yang dapat diketuk: role button, atau group bila berisi tombol lain. */
function card(page, name) {
  return page.getByRole('button', { name }).or(page.getByRole('group', { name })).first();
}

async function openCard(page, name) {
  await card(page, name).click({ position: { x: 150, y: 22 } });
  await page.waitForTimeout(800);
}

/** Tombol di dalam dialog yang sedang terbuka. */
async function dialogTap(page, name) {
  await page.getByRole('alertdialog').or(page.getByRole('dialog')).first().getByRole('button', { name, exact: true }).click();
  await page.waitForTimeout(600);
}

/** Pilih file lewat file chooser (image_picker di web memakai <input type=file>). */
async function chooseFile(page, trigger, filePath) {
  const [chooser] = await Promise.all([page.waitForEvent('filechooser', { timeout: 15_000 }), trigger()]);
  await chooser.setFiles(filePath);
  await page.waitForTimeout(800);
}

/** Kembali satu halaman lewat tombol back di AppBar. */
async function back(page) {
  await page.getByRole('button', { name: 'Kembali' }).first().click();
  await page.waitForTimeout(700);
}

/** Pilihan chip (ChoiceChip/FilterChip tampil sebagai checkbox di semantics). */
async function chip(page, name) {
  const n = typeof name === 'string' ? new RegExp(`^${escapeRe(name)}( \\(\\d+\\))?$`) : name;
  const target = page.getByRole('checkbox', { name: n }).first();
  // deretan chip bisa digulir horizontal; chip di luar layar belum dibangun Flutter
  for (let i = 0; i < 8 && !(await target.count()); i++) {
    await page.getByRole('checkbox').first().hover();
    await page.mouse.wheel(250, 0);
    await page.waitForTimeout(400);
  }
  await target.click();
  await page.waitForTimeout(900);
}

const uniq = (prefix) => `${prefix}${Date.now().toString(36)}`;

/** Escape karakter khusus agar teks bisa dipakai di RegExp. */
function escapeRe(s) {
  return String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

module.exports = {
  API_URL, openApp, field, typeInto, button, tap, seeText, notSeeText,
  login, loginWith, goTab, logout, api, apiToken, dbAvailable, dbScalar, dbExec,
  card, openCard, dialogTap, chooseFile, back, chip, uniq,
};
