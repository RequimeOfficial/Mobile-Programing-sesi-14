#!/usr/bin/env node
// Menyajikan hasil `flutter build web` (folder ../build/web) untuk pengujian.
//   node scripts/serve.js [port]      (default 5500)
const http = require('http');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..', 'build', 'web');
const PORT = parseInt(process.argv[2] || process.env.PORT || '5500', 10);
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.ico': 'image/x-icon',
  '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.otf': 'font/otf', '.css': 'text/css', '.frag': 'text/plain',
};

if (!fs.existsSync(path.join(ROOT, 'index.html'))) {
  console.error(`build/web belum ada. Jalankan dulu: flutter build web --dart-define=API_BASE_URL=<url api>`);
  process.exit(1);
}

http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  let file = path.normalize(path.join(ROOT, url));
  if (!file.startsWith(ROOT)) { res.writeHead(403); return res.end(); }
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) file = path.join(ROOT, 'index.html');
  res.writeHead(200, { 'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
  fs.createReadStream(file).pipe(res);
}).listen(PORT, '127.0.0.1', () => console.log(`BookRent web: http://127.0.0.1:${PORT}  (sumber: ${ROOT})`));
