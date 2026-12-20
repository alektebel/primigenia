// ISL-C: the PROTECT and EROSION masks (128 x 128 over the 3.2 km window, 25 m texels, island.h) made from the shape.
//   node tools/island/caldera_masks.mjs shape.dump params.json out.masks.json
// shape.dump = terrain_cli dump --base of the island without masks. PROTECT holds the authored faces (the crater band and the
// caldera wall band and lines) because thermal scree at 38 degrees would eat them; EROSION is 0 on the floors and the held
// faces and 1.0 to 1.5 on the shoulder, crest and outer flank so gullies and chutes cut down to the band top (brief step 4).
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';
const [, , dumpPath, paramPath, outPath] = process.argv;
const P = JSON.parse(fs.readFileSync(paramPath, 'utf8')).masks, T = loadDump(dumpPath);
const R = 128, texel = T.size / R, tx = i => (i + .5) * texel - T.half;
const prot = new Uint8Array(R * R).fill(128), ero = new Uint8Array(R * R).fill(128), neutral = new Uint8Array(R * R).fill(128);
// steep cells of the shape, on the sim grid
const steep = [], n = T.n;
for (let j = 1; j < n - 1; j++) for (let i = 1; i < n - 1; i++) {
  const x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half;
  const gx = (T.h[j * n + i + 1] - T.h[j * n + i - 1]) / (2 * T.cell), gz = (T.h[(j + 1) * n + i] - T.h[(j - 1) * n + i]) / (2 * T.cell);
  if (deg(Math.hypot(gx, gz)) >= P.steep_deg) steep.push([x, z, T.h[j * n + i]]);
}
// bucket the steep cells per texel for the distance test
const bucket = new Map(), key = (a, b) => a * 1000 + b;
for (const [x, z] of steep) { const a = Math.floor((x + T.half) / texel), b = Math.floor((z + T.half) / texel); const k = key(a, b); if (!bucket.has(k)) bucket.set(k, []); bucket.get(k).push([x, z]); }
const near = (x, z, d) => { const a0 = Math.floor((x - d + T.half) / texel), a1 = Math.floor((x + d + T.half) / texel), b0 = Math.floor((z - d + T.half) / texel), b1 = Math.floor((z + d + T.half) / texel);
  for (let a = a0; a <= a1; a++) for (let b = b0; b <= b1; b++) for (const p of bucket.get(key(a, b)) || []) if (Math.hypot(p[0] - x, p[1] - z) <= d) return true; return false; };
for (let j = 0; j < R; j++) for (let i = 0; i < R; i++) {
  const x = tx(i), z = tx(j), r = Math.hypot(x, z);
  let p = 128, e = 128;
  if (r < P.floor_r) { p = 255; e = 0; }                                  // the prologue floor, hollows and channels: exactly as authored
  else if (near(x, z, P.protect_d)) { p = 255; e = 0; }                   // the held faces
  else if (r < P.crater_flank_r) e = P.shoulder_erosion;                  // shoulder, crest and outer flank of the crater rim: gullies
  else if (T.ground(x, z) < P.floor_max_h) e = P.floor_erosion;            // the caldera floor
  prot[j * R + i] = p; ero[j * R + i] = e;
}
const b64 = a => Buffer.from(a).toString('base64');
fs.writeFileSync(outPath, JSON.stringify({ res: R, climate_bias: b64(neutral), canopy: b64(neutral), erosion: b64(ero), protect: b64(prot) }));
let np = 0, ne0 = 0, ne1 = 0; for (let k = 0; k < R * R; k++) { if (prot[k] > 128) np++; if (ero[k] === 0) ne0++; if (ero[k] > 128) ne1++; }
console.log(`masks: ${steep.length} steep cells; protected texels ${np}, erosion 0 ${ne0}, erosion >1 ${ne1}`);
