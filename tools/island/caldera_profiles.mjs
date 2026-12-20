// ISL-C round 2: radial profiles at 8 azimuths, greybox / round 1 / round 2, as one SVG (the review page inlines it).
//   node tools/island/caldera_profiles.mjs crater|caldera out.svg grey.dump r1.dump r2.dump
// crater: from the nest, r 100..420 m, azimuths 45, 90, ... 360 (the pass, az 0, is left out); greybox is read turned (x, z) -> (z, -x) like caldera_walls.mjs.
// caldera: from (250, 50), r 300..1250 m, 8 azimuths 22.5 + k 45; greybox is not shown.
import fs from 'node:fs';
import { loadDump } from './terrain_dump.mjs';
const [, , mode, out, gp, r1p, r2p] = process.argv;
const sets = mode === 'crater' ? [['greybox', loadDump(gp), '#888', true], ['round 1', loadDump(r1p), '#c0803a'], ['round 2', loadDump(r2p), '#2a7f5f']] : [['round 1', loadDump(r1p), '#c0803a'], ['round 2', loadDump(r2p), '#2a7f5f']];
const c = mode === 'crater' ? [0, 0] : [250, 50], r0 = mode === 'crater' ? 100 : 300, r1 = mode === 'crater' ? 420 : 1250, hmax = mode === 'crater' ? 230 : 380, W = 330, H = 190;
const az = mode === 'crater' ? [45, 90, 135, 180, 225, 270, 315, 350] : [22.5, 67.5, 112.5, 157.5, 202.5, 247.5, 292.5, 337.5];
let svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W * 4 + 10}" height="${H * 2 + 30}" font-family="sans-serif" font-size="11"><rect width="100%" height="100%" fill="#fff"/>`;
az.forEach((a, i) => {
  const ox = (i % 4) * W + 5, oy = Math.floor(i / 4) * (H + 20) + 22, cs = Math.cos(a * Math.PI / 180), sn = Math.sin(a * Math.PI / 180);
  svg += `<g transform="translate(${ox},${oy})"><rect width="${W - 10}" height="${H}" fill="#f7f7f2" stroke="#bbb"/><text x="4" y="-6">azimuth ${a}\u00b0 (x east, z south)</text>`;
  for (const [name, T, col, turn] of sets) {
    let d = ''; for (let r = r0; r <= r1; r += 2) { const x = c[0] + r * cs, z = c[1] + r * sn, h = turn ? T.ground(z, -x) + 60 : T.ground(x, z);   // greybox floor 32 m, drawn lifted to the crater's 92 for comparison
      d += `${d ? 'L' : 'M'}${((r - r0) / (r1 - r0) * (W - 10)).toFixed(1)},${(H - Math.max(0, Math.min(1, (h - 40) / (hmax - 40))) * H).toFixed(1)}`; }
    svg += `<path d="${d}" fill="none" stroke="${col}" stroke-width="1.4"/>`;
  }
  svg += '</g>';
});
sets.forEach(([n, , col], i) => { svg += `<rect x="${10 + i * 110}" y="2" width="14" height="4" fill="${col}"/><text x="${28 + i * 110}" y="8">${n}</text>`; });
svg += '</svg>';
fs.writeFileSync(out, svg); console.log(`wrote ${out}`);
