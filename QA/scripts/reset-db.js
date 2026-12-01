#!/usr/bin/env node
// Mengembalikan database QA ke data seeder sebelum satu putaran pengujian.
// Hanya berjalan untuk database yang namanya diakhiri "_qa" (bukan data dev/produksi).
const { execFileSync } = require('child_process');
const path = require('path');
const { ROOT, env } = require('../lib/env');

const db = env('DB_DATABASE');
if (!/_qa$/.test(db)) {
  console.error(`Ditolak: DB_DATABASE="${db}" bukan database QA (*_qa).`);
  process.exit(1);
}
const backend = path.resolve(ROOT, env('BACKEND_DIR', '../../Mobile-Programing-sesi-13'));
execFileSync(env('PHP_BIN', 'php'), ['artisan', 'migrate:fresh', '--seed', '--force'], {
  cwd: backend,
  stdio: 'inherit',
  env: { ...process.env, DB_DATABASE: db },
});
console.log(`[QA] Database ${db} dikembalikan ke data seeder.`);
