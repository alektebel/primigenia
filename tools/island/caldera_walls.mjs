// ISL-C "wallness" numbers (docs/briefs/isl-c.md step 4): measured on the generated sim grid, the same sampling as the sim.
//   node tools/island/caldera_walls.mjs dump [--gap-az DEG] [--hold DEG] [--json out.json]
// The crater centre is (0, 0). Azimuth a: point (r cos a, r sin a), y south. The gap sector (+-10 degrees) is left out.
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';
const args = process.argv.slice(2), path = args[0];
const opt = (k, d) => { const i = args.indexOf(k); return i > 0 ? Number(args[i + 1]) : d; };
const gapAz = opt('--gap-az', 0), HOLD = opt('--hold', 76), R0 = opt('--r0', 170), R1 = opt('--r1', 330);
const T = loadDump(path), N = 360;
const inGap = a => Math.abs(((a - gapAz + 540) % 360) - 180) <= 10;
const rows = [];
for (let a = 0; a < N; a++) {
  const c = Math.cos(a * Math.PI / 180), s = Math.sin(a * Math.PI / 180), prof = [];
  for (let r = R0; r <= R1; r += 1) prof.push({ r, h: T.ground(r * c, r * s), g: deg(T.grade(r * c, r * s)) });
  // the crest: the first radius (from the floor outward) where the ground is within 4 m of the highest ground on the ray
  let im = 0; prof.forEach((p, i) => { if (p.h > prof[im].h) im = i; });
  let ic = 0; while (prof[ic].h < prof[im].h - 4) ic++;
  let ih = ic; for (let i = ic; i <= Math.min(ic + 15, prof.length - 1); i++) if (prof[i].h > prof[ih].h) ih = i;
  // the longest run of slope >= HOLD below the crest: the hold band (rise in metres, steepest slope)
  let best = { rise: 0, r0: 0, r1: 0 }, run = null;
  for (let i = 0; i <= ic; i++) {
    if (prof[i].g >= HOLD) { if (!run) run = { i0: i }; run.i1 = i; }
    else if (run) { const rise = prof[run.i1].h - prof[run.i0].h; if (rise > best.rise) best = { rise, r0: prof[run.i0].r, r1: prof[run.i1].r, i0: run.i0, i1: run.i1 }; run = null; }
  }
  if (run) { const rise = prof[run.i1].h - prof[run.i0].h; if (rise > best.rise) best = { rise, r0: prof[run.i0].r, r1: prof[run.i1].r, i0: run.i0, i1: run.i1 }; }
  // zones: scree apron (a run of 25..40 degrees, at least 6 m of rise) below the band; shoulder (30..55) above it
  const zone = (lo, hi, from, to, minRise) => { let br = 0, rr = null; for (let i = from; i <= to; i++) { const ok = prof[i].g >= lo && prof[i].g <= hi; if (ok) { if (!rr) rr = i; } else if (rr !== null) { br = Math.max(br, prof[i - 1].h - prof[rr].h); rr = null; } } if (rr !== null) br = Math.max(br, prof[to].h - prof[rr].h); return br >= minRise; };
  const hasBand = best.rise >= 15;
  const apron = hasBand && zone(25, 42, 0, best.i0 ?? 0, 6), shoulder = hasBand && zone(30, 55, (best.i1 ?? 0), ih, 3);
  const floorH = T.ground(0, 0);
  rows.push({ a, crestR: prof[ic].r, crestH: prof[ih].h, bandRise: best.rise, bandR0: best.r0, apron, shoulder, hasBand,
    elev: Math.atan2(prof[ic].h - (floorH + 2), prof[ic].r) * 180 / Math.PI, maxG: Math.max(...prof.map(p => p.g)) });
}
const use = rows.filter(r => !inGap(r.a));
const mean = v => v.reduce((x, y) => x + y, 0) / v.length, sd = v => { const m = mean(v); return Math.sqrt(mean(v.map(x => (x - m) ** 2))); };
const H = use.map(r => r.crestH), Rr = use.map(r => r.crestR), E = use.map(r => r.elev);
// harmonic content around the whole turn (the gap sector is filled by linear interpolation): the share of the variance in
// each whole number of cycles per turn (Parseval), reported for the crest height and for the crest radius
const filled = key => { const f = rows.map(r => r[key]); for (let a = 0; a < N; a++) if (inGap(a)) { let lo = a, hi = a; while (inGap(lo)) lo = (lo + N - 1) % N; while (inGap(hi)) hi = (hi + 1) % N; const span = (hi - lo + N) % N, t = ((a - lo + N) % N) / span; f[a] = f[lo] * (1 - t) + f[hi] * t; } return f; };
const spectrum = key => { const f = filled(key), mu = mean(f), x = f.map(v => v - mu), tot = x.reduce((s, v) => s + v * v, 0) || 1, sh = [];
  for (let k = 1; k < N / 2; k++) { let re = 0, im = 0; for (let n = 0; n < N; n++) { const t = 2 * Math.PI * k * n / N; re += x[n] * Math.cos(t); im -= x[n] * Math.sin(t); } sh.push((2 * (re * re + im * im) / N) / tot); }
  const hi8 = sh.slice(8).map((v, i) => [i + 9, v]).sort((p, q) => q[1] - p[1])[0];
  return { max_share_above_8: +hi8[1].toFixed(3), at_cycles: hi8[0], top: sh.map((v, i) => [i + 1, +v.toFixed(3)]).sort((p, q) => q[1] - p[1]).slice(0, 3).map(([c, v]) => `${c}:${v}`) }; };
const out = {
  file: path, hold_deg: HOLD, gap_az: gapAz,
  crest_height_range_m: Math.max(...H) - Math.min(...H), crest_height_std_m: sd(H),
  crest_radius_std_m: sd(Rr), crest_radius_min_max_m: [Math.min(...Rr), Math.max(...Rr)],
  crest_height_harmonics: spectrum('crestH'), crest_radius_harmonics: spectrum('crestR'),
  crest_elevation_range_deg: Math.max(...E) - Math.min(...E),
  three_zones_pct: 100 * use.filter(r => r.hasBand && r.apron && r.shoulder).length / use.length,
  band_present_pct: 100 * use.filter(r => r.hasBand).length / use.length,
  band_rise_min_m: Math.min(...use.map(r => r.bandRise)), band_rise_mean_m: mean(use.map(r => r.bandRise)),
  steepest_deg_min_over_azimuths: Math.min(...use.map(r => r.maxG)),
  crest_height_min_max_m: [Math.min(...H), Math.max(...H)],
};
console.log(JSON.stringify(out, null, 1));
const j = args.indexOf('--json'); if (j > 0) fs.writeFileSync(args[j + 1], JSON.stringify({ ...out, rows: use.filter(r => r.a % 5 === 0) }, null, 1));
