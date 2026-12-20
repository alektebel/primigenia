// ISL-C evidence: top-down maps of a terrain_cli dump as PPM (convert to JPG with ImageMagick).
//   node tools/island/caldera_map.mjs dump out.ppm [shade|bands] [--gates caldera.gates.json] [--lines lines.json] [--crop cx,cz,size] [--px 1024]
// shade = hillshade over a height tint. bands = slope classes: < 51.6 (plain-walkable) / 51.6..band low / band / above the band / cliff.
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';
const a = process.argv.slice(2), T = loadDump(a[0]), out = a[1], mode = a[2] || 'shade';
const opt = k => { const i = a.indexOf(k); return i > 0 ? a[i + 1] : null; };
const gates = JSON.parse(fs.readFileSync(opt('--gates') || 'data/islands/caldera.gates.json', 'utf8'));
const [lo, hi] = gates.wall_band_deg, cliff = hi + gates.cliff_margin_deg;
const crop = (opt('--crop') || `0,0,${T.size}`).split(',').map(Number), px = Number(opt('--px') || 1024);
const [cx, cz, size] = crop, img = Buffer.alloc(px * px * 3);
const marks = opt('--marks') ? JSON.parse(fs.readFileSync(opt('--marks'), 'utf8')) : [];
let hmin = 1e9, hmax = -1e9; for (const v of T.h) { if (v < hmin) hmin = v; if (v > hmax) hmax = v; }
for (let j = 0; j < px; j++) for (let i = 0; i < px; i++) {
  const x = cx - size / 2 + (i + .5) * size / px, z = cz - size / 2 + (j + .5) * size / px, o = (j * px + i) * 3;
  const h = T.ground(x, z), g = deg(T.grade(x, z, 1));
  let c;
  if (mode === 'bands') {
    c = g < 51.6 ? [90, 140, 90] : g < lo ? [210, 190, 80] : g <= hi ? [230, 130, 40] : g < cliff ? [200, 60, 50] : [90, 20, 20];
    const k = .55 + .45 * Math.max(0, Math.min(1, (T.ground(x - 2, z - 2) - T.ground(x + 2, z + 2)) / 8 + .5)); c = c.map(v => v * k);
  } else {
    const sh = Math.max(0, Math.min(1, .5 + (T.ground(x - 3, z - 3) - T.ground(x + 3, z + 3)) / 14)), t = (h - hmin) / (hmax - hmin);
    c = [60 + 150 * t, 90 + 110 * t, 70 + 60 * t].map(v => v * (.45 + .75 * sh));
  }
  img[o] = Math.min(255, c[0]); img[o + 1] = Math.min(255, c[1]); img[o + 2] = Math.min(255, c[2]);
}
const dot = (x, z, col, r = 3) => { const i = Math.round((x - (cx - size / 2)) / size * px), j = Math.round((z - (cz - size / 2)) / size * px);
  for (let dj = -r; dj <= r; dj++) for (let di = -r; di <= r; di++) { const ii = i + di, jj = j + dj; if (ii < 0 || jj < 0 || ii >= px || jj >= px) continue; const o = (jj * px + ii) * 3; img[o] = col[0]; img[o + 1] = col[1]; img[o + 2] = col[2]; } };
for (const m of marks) dot(m.x, m.z, m.col || [255, 255, 255], m.r || 3);
fs.writeFileSync(out, Buffer.concat([Buffer.from(`P6 ${px} ${px} 255\n`), img]));
