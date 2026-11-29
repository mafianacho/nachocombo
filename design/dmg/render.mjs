#!/usr/bin/env node
// Renders design/dmg/background.html to background.png (1x) and background@2x.png with headless Chromium, then checks that
// the area under the two Finder icon labels stays at relative luminance min..max of layout.json (the label colour is black in
// light mode and white in dark mode and cannot be changed, so the picture has to suit both).
// usage: PLAYWRIGHT_CORE=/path/to/node_modules/playwright-core [CHROMIUM=/path/to/chrome] \
//        node design/dmg/render.mjs [out dir, default design/dmg] [--preview]
// --preview also writes build/dmg-preview/preview-light.png and -dark.png (stand-ins for the Finder icons and labels, not committed).
// Serves the repository on a loopback port only; fails on console errors, missing files or a luminance outside the range.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
const args = process.argv.slice(2);
const preview = args.includes('--preview');
const out = path.resolve(args.find((a) => !a.startsWith('--')) || path.join(root, 'design/dmg'));
const pwPath = process.env.PLAYWRIGHT_CORE;
if (!pwPath) { console.error('set PLAYWRIGHT_CORE to a playwright-core directory'); process.exit(2); }
const { chromium } = await import(pathToFileURL(path.join(pwPath, 'index.mjs')).href);
const L = JSON.parse(fs.readFileSync(path.join(root, 'design/dmg/layout.json'), 'utf8'));

const types = { '.html': 'text/html; charset=utf-8', '.css': 'text/css', '.js': 'text/javascript', '.json': 'application/json',
  '.png': 'image/png', '.ttf': 'font/ttf', '.otf': 'font/otf' };
const missing = [];
const server = http.createServer((req, res) => {
  const p = path.normalize(decodeURIComponent(new URL(req.url, 'http://x').pathname));
  const f = path.join(root, p);
  if (!f.startsWith(root + path.sep) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { missing.push(p); res.writeHead(404); return res.end(); }
  res.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream' });
  fs.createReadStream(f).pipe(res);
});
await new Promise((r) => server.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${server.address().port}/design/dmg/background.html`;

const browser = await chromium.launch({ executablePath: process.env.CHROMIUM || undefined, args: ['--font-render-hinting=none'] });
fs.mkdirSync(out, { recursive: true });
const errors = [];
async function shoot(scale, query, file, dir = out) {
  const ctx = await browser.newContext({ deviceScaleFactor: scale, viewport: { width: 900, height: 600 }, reducedMotion: 'reduce' });
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(base + query);
  await page.waitForSelector('body[data-ready="1"]');
  await page.waitForFunction(() => [...document.images].every((i) => i.complete && i.naturalWidth > 0));
  const buf = await (await page.$('#stage')).screenshot({ path: path.join(dir, file) });
  await ctx.close();
  return buf;
}
const png1 = await shoot(1, '', 'background.png');
await shoot(2, '', 'background@2x.png');
if (preview) {
  const pdir = path.join(root, 'build/dmg-preview');
  fs.mkdirSync(pdir, { recursive: true });
  await shoot(2, '?preview=light&guides=1', 'preview-light.png', pdir);
  await shoot(2, '?preview=dark&guides=1', 'preview-dark.png', pdir);
}

// luminance under the labels, measured on the 1x picture
const page = await (await browser.newContext()).newPage();
const stats = await page.evaluate(async ({ b64, L }) => {
  const img = new Image(); img.src = 'data:image/png;base64,' + b64; await img.decode();
  const c = document.createElement('canvas'); c.width = img.width; c.height = img.height;
  const g = c.getContext('2d'); g.drawImage(img, 0, 0);
  const lin = (v) => { v /= 255; return v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4; };
  const res = { width: img.width, height: img.height, zones: {} };
  for (const [k, it] of Object.entries(L.icons)) {
    const z = L.labelZone;
    const d = g.getImageData(Math.round(it.x - z.halfWidth), z.top, z.halfWidth * 2, z.bottom - z.top).data;
    let min = 9, max = -1, sum = 0, n = 0;
    for (let i = 0; i < d.length; i += 4) {
      const y = 0.2126 * lin(d[i]) + 0.7152 * lin(d[i + 1]) + 0.0722 * lin(d[i + 2]);
      min = Math.min(min, y); max = Math.max(max, y); sum += y; n++;
    }
    res.zones[k] = { min, max, mean: sum / n };
  }
  return res;
}, { b64: png1.toString('base64'), L });
await browser.close();
server.close();

let ok = errors.length === 0 && missing.length === 0;
if (stats.width !== L.window.width || stats.height !== L.window.height) { console.error(`1x picture is ${stats.width}x${stats.height}, layout wants ${L.window.width}x${L.window.height}`); ok = false; }
const ratioBlack = (y) => (y + 0.05) / 0.05, ratioWhite = (y) => 1.05 / (y + 0.05);
for (const [k, s] of Object.entries(stats.zones)) {
  const inRange = s.min >= L.labelLuminance.min && s.max <= L.labelLuminance.max;
  ok = ok && inRange;
  const worstBlack = ratioBlack(s.min), worstWhite = ratioWhite(s.max);
  console.log(`${k}: luminance min ${s.min.toFixed(3)} mean ${s.mean.toFixed(3)} max ${s.max.toFixed(3)} | black label >= ${worstBlack.toFixed(2)}:1, white label >= ${worstWhite.toFixed(2)}:1 (mean ${ratioBlack(s.mean).toFixed(2)} / ${ratioWhite(s.mean).toFixed(2)}) ${inRange ? 'ok' : 'OUT OF RANGE'}`);
}
console.log(`wrote background.png ${stats.width}x${stats.height} and background@2x.png in ${path.relative(root, out) || out}`);
if (errors.length || missing.length) console.error('console errors:', errors, 'missing files:', missing);
process.exit(ok ? 0 : 1);
