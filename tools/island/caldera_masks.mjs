// ISL-C round 2: the PROTECT and EROSION masks (128 x 128 over the 3.2 km window, 25 m texels, island.h), made from the ONE terrain's shape.
//   import { makeMasks } from './caldera_masks.mjs'      or      node tools/island/caldera_masks.mjs shape.dump params.json out.masks.json
// shape.dump = terrain_cli dump --base of the island without masks, with the game's warp (so the crown is where the sim puts it).
// PROTECT 255 holds every cell within `protect_d` metres of a cell steeper than `steep_deg` (the crowns, the climbing crux, the slot walls,
// the lava fronts) and the crater floor: the held height is the authored height, so thermal scree and droplets cannot eat the crown or the crux.
// EROSION: 0 on the floor and on the protected strips (exactly as authored); 1.25 (160) on the crater's apron, mid slope and outer flank, 1.0 (128)
// on the caldera's slopes, 0.5 (64) on the caldera floors, 1.0 elsewhere. 25 m texels cannot hold anything finer, so the strip covers about 20 m of
// upper slope as well; calibration sees that.
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';

export function makeMasks(T, P) {
  const R = 128, texel = T.size / R, tx = i => (i + .5) * texel - T.half, n = T.n;
  const prot = new Uint8Array(R * R).fill(128), ero = new Uint8Array(R * R).fill(128), neutral = new Uint8Array(R * R).fill(128);
  const bucket = new Map(), key = (a, b) => a * 1000 + b;
  let steep = 0;
  for (let j = 1; j < n - 1; j++) for (let i = 1; i < n - 1; i++) {
    const gx = (T.h[j * n + i + 1] - T.h[j * n + i - 1]) / (2 * T.cell), gz = (T.h[(j + 1) * n + i] - T.h[(j - 1) * n + i]) / (2 * T.cell);
    if (deg(Math.hypot(gx, gz)) < P.steep_deg) continue;
    const x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half;
    const a = Math.floor((x + T.half) / texel), b = Math.floor((z + T.half) / texel), k = key(a, b);
    if (!bucket.has(k)) bucket.set(k, []); bucket.get(k).push([x, z]); steep++;
  }
  const near = (x, z, d) => { const a0 = Math.floor((x - d + T.half) / texel), a1 = Math.floor((x + d + T.half) / texel), b0 = Math.floor((z - d + T.half) / texel), b1 = Math.floor((z + d + T.half) / texel);
    for (let a = a0; a <= a1; a++) for (let b = b0; b <= b1; b++) for (const p of bucket.get(key(a, b)) || []) if (Math.hypot(p[0] - x, p[1] - z) <= d) return true; return false; };
  const [cx, cz] = P.caldera_centre, ex = P.caldera_radii[0] * P.caldera_flank, ez = P.caldera_radii[1] * P.caldera_flank;
  for (let j = 0; j < R; j++) for (let i = 0; i < R; i++) {
    const x = tx(i), z = tx(j), r = Math.hypot(x, z), g = T.ground(x, z);
    let p = 128, e = 128;
    const inCal = ((x - cx) / ex) ** 2 + ((z - cz) / ez) ** 2 < 1;
    if (r < P.floor_r) { p = 255; e = 0; }                                   // the prologue floor, hollows and channels: exactly as authored
    else if (near(x, z, P.protect_d)) { p = 255; e = 0; }                    // crowns, crux, slot, lava fronts
    else if (r < P.crater_flank_r) e = P.crater_erosion;                     // apron, mid slope and outer flank of the crater: gullies and fans
    else if (inCal && g < P.floor_max_h) e = P.floor_erosion;                // the caldera floors
    else if (inCal) e = P.caldera_erosion;                                   // the caldera's slopes
    prot[j * R + i] = p; ero[j * R + i] = e;
  }
  const b64 = a => Buffer.from(a).toString('base64');
  let np = 0, ne0 = 0, ne1 = 0; for (let k = 0; k < R * R; k++) { if (prot[k] > 128) np++; if (ero[k] === 0) ne0++; if (ero[k] > 128) ne1++; }
  return { masks: { res: R, climate_bias: b64(neutral), canopy: b64(neutral), erosion: b64(ero), protect: b64(prot) }, stats: { steep_cells: steep, protected_texels: np, erosion0_texels: ne0, erosion_gt1_texels: ne1 } };
}
if (process.argv[1] && /caldera_masks\.mjs$/.test(process.argv[1])) {
  const [, , dumpPath, paramPath, outPath] = process.argv;
  const out = makeMasks(loadDump(dumpPath), JSON.parse(fs.readFileSync(paramPath, 'utf8')).masks);
  fs.writeFileSync(outPath, JSON.stringify(out.masks));
  console.log(`masks: ${JSON.stringify(out.stats)}`);
}
