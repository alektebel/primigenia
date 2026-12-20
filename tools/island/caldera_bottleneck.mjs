// ISL-C round 3: the bottleneck map. For every node, the smallest grip a walker needs to reach it from the nest: the minimax over all paths of the
// steepest edge (the same edge table as tests/test_caldera_gate.c: the steepest 0.5 m-sampled gradient along each node-to-node edge, 8 neighbours).
// A body whose flood limit is L reaches exactly the nodes whose bottleneck is <= L, so this one pass replaces a flood per body.
//   import { bottleneck } from './caldera_bottleneck.mjs'
//   node tools/island/caldera_bottleneck.mjs <final.dump> [--sealed] [--json out.json]     prints the crest bottleneck per 5 degrees
// Crests, tolerances, the sealed corridor and the falls seal are the gate test's (CREST_R_TOL 6, CREST_H_TOL 4, NEST_OUT 400, gap x 190..300 |z| < 30).
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';

const NAZ = 720, NEST_OUT = 400, TOL_R = 6, TOL_H = 4;
const DX = [1, 0, 1, -1, -1, 0, -1, 1], DZ = [0, 1, 1, 1, 0, -1, -1, -1];
export const azOf = (cx, cz, x, z) => Math.atan2(z - cz, x - cx) * 180 / Math.PI;
export const azIdx = a => Math.floor((((a % 360) + 720) % 360) * 2 + .5) % NAZ;

export function edgeTable(T) {
  const n = T.n, EG = [0, 1, 2, 3].map(() => new Float32Array(n * n));
  const nx = i => (i + .5) * T.cell - T.half;
  const eg = (ax, az, bx, bz) => {
    const d = Math.hypot(bx - ax, bz - az), steps = Math.ceil(d / .5); let m = 0;
    for (let s = 0; s <= steps; s++) { const t = s / steps, g = T.grade(ax + (bx - ax) * t, az + (bz - az) * t); if (g > m) m = g; }
    return deg(m);
  };
  for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) for (let d = 0; d < 4; d++) {
    const ni = i + DX[d], nj = j + DZ[d];
    EG[d][j * n + i] = (ni < 0 || nj < 0 || ni >= n || nj >= n) ? 99 : eg(nx(i), nx(j), nx(ni), nx(nj));
  }
  return EG;
}
export function crestTable(T, cx, cz, r0, r1, nest) {
  const r = new Float32Array(NAZ), h = new Float32Array(NAZ);
  for (let k = 0; k < NAZ; k++) {
    const a = k * .5 * Math.PI / 180; let bh = -1e9, br = r0;
    for (let rr = r0; rr <= r1; rr += 1) {
      const px = cx + Math.cos(a) * rr, pz = cz + Math.sin(a) * rr;
      if (nest && Math.hypot(px - nest[0], pz - nest[1]) < NEST_OUT) continue;
      const g = T.ground(px, pz); if (g > bh) { bh = g; br = rr; }
    }
    r[k] = br; h[k] = bh;
  }
  return { cx, cz, r, h };
}
const atCrest = (c, x, z, h) => { const k = azIdx(azOf(c.cx, c.cz, x, z)), r = Math.hypot(x - c.cx, z - c.cz); return r > c.r[k] + TOL_R || (Math.abs(r - c.r[k]) <= TOL_R && h >= c.h[k] - TOL_H); };

// returns { lab: Float32Array bottleneck (Infinity = unreached), CAL, CRA }; sealed: the pass corridor is a wall; terminal: crest cells of the caldera are not expanded
export function bottleneck(T, EG, { nest = [0, 0], cal = [250, 50], sealed = false, sealFalls = true, expandCrest = false } = {}) {
  const n = T.n, nn = n * n, nx = i => (i + .5) * T.cell - T.half;
  const CAL = crestTable(T, cal[0], cal[1], 500, 1200, nest), CRA = crestTable(T, nest[0], nest[1], 180, NEST_OUT, null);
  const parent = new Int32Array(nn).fill(-1), lab = new Float32Array(nn).fill(Infinity), done = new Uint8Array(nn), isCrest = new Uint8Array(nn), isOut = new Uint8Array(nn);
  const inGap = (x, z) => x >= 190 && x <= 300 && Math.abs(z - nest[1]) < 30;
  const inFalls = (x, z) => { if (x < 1150 || x > 1370) return false; const zc = 360 - (x - 1100) * (60 / 260); return Math.abs(z - zc) < 25; };
  const B = 1801, buckets = Array.from({ length: B }, () => []);
  const start = Math.floor((nest[0] + T.half) / T.cell) + Math.floor((nest[1] + T.half) / T.cell) * n;
  lab[start] = 0; buckets[0].push(start);
  for (let b = 0; b < B; b++) {
    const q = buckets[b];
    while (q.length) {
      const k = q.pop(); if (done[k]) continue; done[k] = 1;
      const i = k % n, j = (k - i) / n, ax = nx(i), az = nx(j), cur = lab[k];
      if ((isCrest[k] || isOut[k]) && !expandCrest) continue;
      for (let d = 0; d < 8; d++) {
        const ni = i + DX[d], nj = j + DZ[d]; if (ni < 0 || nj < 0 || ni >= n || nj >= n) continue;
        const nk = nj * n + ni; if (done[nk]) continue;
        const bx = nx(ni), bz = nx(nj);
        if (sealed && (inGap(ax, az) || inGap(bx, bz))) continue;
        if (sealFalls && (inFalls(ax, az) || inFalls(bx, bz))) continue;
        const g = d < 4 ? EG[d][k] : EG[d === 4 ? 0 : d === 5 ? 1 : d === 6 ? 2 : 3][nk];
        const v = Math.max(cur, g); if (v >= lab[nk]) continue;
        lab[nk] = v; parent[nk] = k;
        const rn = Math.hypot(bx - nest[0], bz - nest[1]);
        if (rn > NEST_OUT && atCrest(CAL, bx, bz, T.ground(bx, bz))) isCrest[nk] = 1;
        else if (sealed && rn <= NEST_OUT) { const az = azOf(nest[0], nest[1], bx, bz); if (Math.abs(((az + 540) % 360) - 180) > 15 && rn > CRA.r[azIdx(az)] + TOL_R) isOut[nk] = 1; }
        buckets[Math.min(B - 1, Math.round(v * 20))].push(nk);
      }
    }
  }
  return { lab, parent, isCrest, isOut, CAL, CRA, n, T };
}
// the crest bottleneck per half-degree ray from the caldera centre (min over the crest cells on that ray; Infinity when none are reached)
export function crestByAz(T, R) {
  const n = T.n, out = new Float32Array(NAZ).fill(Infinity), where = new Array(NAZ);
  for (let k = 0; k < n * n; k++) if (R.isCrest[k] && R.lab[k] < Infinity) {
    const i = k % n, j = (k - i) / n, x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half, a = azIdx(azOf(R.CAL.cx, R.CAL.cz, x, z));
    if (R.lab[k] < out[a]) { out[a] = R.lab[k]; where[a] = [x, z]; }
  }
  return { out, where };
}
// the crater: the bottleneck of the nodes outside the crater's own crest (outside the gap azimuth); per 1 degree of azimuth from the nest
export function craterByAz(T, R, nest = [0, 0]) {
  const n = T.n, out = new Float32Array(360).fill(Infinity);
  for (let k = 0; k < n * n; k++) if (R.lab[k] < Infinity) {
    const i = k % n, j = (k - i) / n, x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half, rn = Math.hypot(x - nest[0], z - nest[1]);
    if (rn > NEST_OUT) continue;
    const az = azOf(nest[0], nest[1], x, z), ai = ((Math.floor(az) % 360) + 360) % 360;
    if (Math.abs(((az + 540) % 360) - 180) <= 15) continue;     // gap sector
    if (R.isOut[k] && R.lab[k] < out[ai]) out[ai] = R.lab[k];
  }
  return out;
}
if (process.argv[1] && /caldera_bottleneck\.mjs$/.test(process.argv[1])) {
  const a = process.argv.slice(2), T = loadDump(a[0]), t0 = Date.now();
  const EG = edgeTable(T); console.error(`edge table ${(Date.now() - t0) / 1000}s`);
  const sealed = a.includes('--sealed'), R = bottleneck(T, EG, { sealed });
  console.error(`flood ${(Date.now() - t0) / 1000}s`);
  const c = crestByAz(T, R), cr = craterByAz(T, R);
  const row = [];
  for (let d = -180; d < 180; d += 5) { let m = Infinity; for (let k = 0; k < NAZ; k++) { const az = k * .5 > 180 ? k * .5 - 360 : k * .5; if (az >= d && az < d + 5 && c.out[k] < m) m = c.out[k]; } row.push(`${d}:${m === Infinity ? '-' : m.toFixed(1)}`); }
  console.log('caldera crest bottleneck by 5 deg (az from the caldera centre):\n' + row.join(' '));
  const cm = []; for (let d = 0; d < 360; d += 10) { let m = Infinity; for (let k = d; k < d + 10; k++) m = Math.min(m, cr[k]); cm.push(`${d}:${m === Infinity ? '-' : m.toFixed(1)}`); }
  console.log((sealed ? 'sealed ' : 'open ') + 'crater outside the rim, bottleneck by 10 deg:\n' + cm.join(' '));
  if (a.includes('--json')) fs.writeFileSync(a[a.indexOf('--json') + 1], JSON.stringify({ caldera: [...c.out].map(v => v === Infinity ? null : +v.toFixed(2)), crater: [...cr].map(v => v === Infinity ? null : +v.toFixed(2)) }));
}

// the path to a crest cell: [{x, z, h, lab}] from the nest; the steepest step of the path is where the crossing happens
export function tracePath(R, k) {
  const T = R.T, n = R.n, out = [];
  for (; k >= 0; k = R.parent[k]) { const i = k % n, j = (k - i) / n, x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half; out.push({ x, z, h: T.ground(x, z), lab: R.lab[k] }); }
  return out.reverse();
}
// the crest cell of lowest label within an azimuth window (degrees from the caldera centre)
export function weakestCrest(R, lo, hi) {
  const T = R.T, n = R.n; let best = -1;
  for (let k = 0; k < n * n; k++) if (R.isCrest[k] && R.lab[k] < Infinity) {
    const i = k % n, j = (k - i) / n, x = (i + .5) * T.cell - T.half, z = (j + .5) * T.cell - T.half, a = azOf(R.CAL.cx, R.CAL.cz, x, z);
    if (a >= lo && a <= hi && (best < 0 || R.lab[k] < R.lab[best])) best = k;
  }
  return best;
}
