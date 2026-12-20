// ISL-C round 2: the wall-likeness numbers W1 to W5 (docs/briefs/isl-c2.md step 9), measured on the sim grid of a terrain_cli dump,
// the same sampling as the sim (terrain_dump.mjs).
//   node tools/island/caldera_walls.mjs dump.dump --mode crater|caldera [--gap-az 0 --gap-half 15] [--rotate-grid] [--json out.json]
// crater : centre (0,0), the floor edge r = 175 m, the rim out to r 420; the gap sector is left out. For the greybox dump (pass facing -z, window 1600 m)
//          pass --turn-greybox: its points are read turned (x, y) -> (-y, x) so the pass faces east like the caldera island's.
// caldera: viewpoints on the floor, rays from (250, 50) in 1 degree steps over r 300..1500, the crater's disc (r < 450 from the origin) ignored.
// The crest of a ray is where the elevation angle seen from the eye (2 m above the ground at the viewpoint) is highest: the skyline, which is
// what the owner sees, not the highest ground (a summit set back behind the crest does not count).
import fs from 'node:fs';
import { loadDump, deg } from './terrain_dump.mjs';

const mean = v => v.reduce((x, y) => x + y, 0) / (v.length || 1), sd = v => { const m = mean(v); return Math.sqrt(mean(v.map(x => (x - m) ** 2))); };
const pct = (v, p) => { const s = [...v].sort((a, b) => a - b); return s.length ? s[Math.min(s.length - 1, Math.floor(p * s.length))] : NaN; };
const angDiff = (a, b) => Math.abs(((a - b + 540) % 360) - 180);

export function measure(T0, o) {
  const turn = o.turn;                                                   // greybox: read turned so the pass faces east
  const T = turn ? { ...T0, ground: (x, z) => T0.ground(z, -x), grade: (x, z, s) => T0.grade(z, -x, s) } : T0;   // turned point (x, z) <- greybox (z, -x)
  const G = (x, z) => T.ground(x, z), GR = (x, z) => deg(T.grade(x, z));
  const mode = o.mode, gapAz = o.gapAz ?? 0, gapHalf = o.gapHalf ?? 15;
  const inGap = a => mode === 'crater' && angDiff(a, gapAz) <= gapHalf;
  const res = { mode };
  const eyeH = 2;
  if (mode === 'crater') {
    const c = [0, 0], R0 = o.floorR ?? 175, R1 = o.r1 ?? 420, rows = [], N = 360;
    const floorH = G(0, 0);
    for (let a = 0; a < N; a++) {
      const cs = Math.cos(a * Math.PI / 180), sn = Math.sin(a * Math.PI / 180), prof = [];
      for (let r = 0; r <= R1; r += 1) prof.push({ r, h: G(r * cs, r * sn), g: GR(r * cs, r * sn) });
      let ic = R0, ang = -9; for (let r = R0; r <= R1; r++) { const e = Math.atan2(prof[r].h - (floorH + eyeH), r) * 180 / Math.PI; if (e > ang) { ang = e; ic = r; } }
      rows.push(rowStats(prof, R0, ic, a, ang));
    }
    res.rows = rows; res.use = rows.filter(r => !inGap(r.a));
    res.views = [[0, 0], ...Array.from({ length: 8 }, (_, k) => [150 * Math.cos(k * Math.PI / 4), 150 * Math.sin(k * Math.PI / 4)])];
    res.isRim = (x, z) => { const r = Math.hypot(x, z); return r > R0 + 8 && r < R1 && !inGap(Math.atan2(z, x) * 180 / Math.PI); };
  } else {
    const c = o.centre ?? [250, 50], R1 = 1500, rows = [], N = 360;
    const prm = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8')).caldera, floorH = o.floorH ?? 105;
    const nomR = az => { const e = prm.crown.pts.map(p => [p[0], p[1]]); e.push([e[0][0] + 360, e[0][1]]); const a = ((az + 180) % 360 + 360) % 360 - 180; for (let i = 0; i + 1 < e.length; i++) for (const aa of [a, a + 360]) if (e[i][0] <= aa && aa <= e[i + 1][0]) return e[i][1] + (e[i + 1][1] - e[i][1]) * (aa - e[i][0]) / (e[i + 1][0] - e[i][0]); return e[0][1]; };
    for (let a = 0; a < N; a++) {
      const az = a > 180 ? a - 360 : a, cs = Math.cos(a * Math.PI / 180), sn = Math.sin(a * Math.PI / 180), prof = [], rn = nomR(az);
      for (let r = 0; r <= R1; r += 2) { const x = c[0] + r * cs, z = c[1] + r * sn; prof.push({ r, h: G(x, z), g: GR(x, z) }); }
      let ic = -1, ang = -9;   // the crest: the highest elevation angle within 150 m of the crown's nominal radius (a summit set back behind it, or the volcano, does not count)
      for (let i = 0; i < prof.length; i++) { const p = prof[i]; if (p.r < rn - 150 || p.r > rn + 150) continue; const e = Math.atan2(p.h - (floorH + eyeH), p.r) * 180 / Math.PI; if (e > ang) { ang = e; ic = i; } }
      let i0 = ic; while (i0 > 0 && prof[i0].h > floorH + 20) i0--;     // the floor edge: coming down from the crest, the ground at floor level + 20 m
      rows.push(rowStats(prof, i0, ic, az, ang));
    }
    const exW = a => o.excludeWest && angDiff(a, 180) <= 30;   // round 3: the western volcano sector (az 180 +- 30 from the caldera centre) reported apart
    res.rows = rows; res.use = rows.filter(r => !exW(r.a)); res.views = o.views ?? [[700, 120], [520, -330], [520, 430], [-90, 520], [-300, -300]];
    res.isRim = (x, z) => Math.hypot(x, z) > 450 && G(x, z) > floorH + 25 && Math.hypot(x - c[0], z - c[1]) > 300 && !exW(Math.atan2(z - c[1], x - c[0]) * 180 / Math.PI);
  }
  const use = res.use, H = use.map(r => r.crestH), Rr = use.map(r => r.crestR), E = use.map(r => r.elev);
  const filled = key => { const f = res.rows.map(r => r[key]); if (mode === 'crater') for (let a = 0; a < 360; a++) if (inGap(a)) { let lo = a, hi = a; while (inGap(lo)) lo = (lo + 359) % 360; while (inGap(hi)) hi = (hi + 1) % 360; const span = (hi - lo + 360) % 360, t = ((a - lo + 360) % 360) / span; f[a] = f[lo] * (1 - t) + f[hi] * t; } return f; };
  const ellipse = a => { const rx = 1000, ry = 900, t = a * Math.PI / 180; return 1 / Math.sqrt((Math.cos(t) / rx) ** 2 + (Math.sin(t) / ry) ** 2); };   // §8.2 ellipse seen from its centre
  const spectrum = (key, resid) => { let f = filled(key); if (resid) f = f.map((v, a) => v - ellipse(a)); const mu = mean(f), x = f.map(v => v - mu), tot = x.reduce((s, v) => s + v * v, 0) || 1, sh = [];
    for (let k = 1; k < 180; k++) { let re = 0, im = 0; for (let n = 0; n < 360; n++) { const t = 2 * Math.PI * k * n / 360; re += x[n] * Math.cos(t); im -= x[n] * Math.sin(t); } sh.push((2 * (re * re + im * im) / 360) / tot); }
    return { low_2_5_max: +Math.max(...sh.slice(1, 5)).toFixed(3), above_8_max: +Math.max(...sh.slice(8)).toFixed(3), top3: sh.map((v, i) => [i + 1, +v.toFixed(3)]).sort((p, q) => q[1] - p[1]).slice(0, 3).map(([k, v]) => `${k}:${v}`) }; };
  const steepShare = use.map(r => r.steepShare), mid = use.map(r => r.steepMid).filter(v => !Number.isNaN(v));
  res.W1 = { crest_h_range_m: Math.max(...H) - Math.min(...H), crest_h_std_m: sd(H), crest_elev_range_deg: Math.max(...E) - Math.min(...E), crest_h_min_max: [Math.min(...H), Math.max(...H)] };
  res.W2 = { crest_r_std_m: sd(mode === 'caldera' ? use.map(r => r.crestR - ellipse(r.a)) : Rr), crest_r_min_max: [Math.min(...Rr), Math.max(...Rr)], r_harmonics: spectrum('crestR', mode === 'caldera') };
  res.W3 = { steep60_share_median: pct(steepShare, .5), steep60_share_p90: pct(steepShare, .9), steep_mid_frac_ge: mid.length ? pct(mid, .2) : NaN, azimuths_mid_ge_target_pct: 100 * use.filter(r => r.steepMid >= (mode === 'crater' ? .75 : .80)).length / use.length };
  res.W5 = { three_zones_pct: 100 * use.filter(r => r.zones).length / use.length };
  res.W4 = panorama(T, res);
  res.crown = { steepest_min_over_az: Math.min(...use.map(r => r.maxG)), steepest_p10: pct(use.map(r => r.maxG), .1), azimuths_below_72: use.filter(r => r.maxG < 72).map(r => r.a) };
  delete res.rows; delete res.use; delete res.views; delete res.isRim;
  return res;
  function rowStats(prof, i0, ic, a, ang, stepped) {
    // prof from the floor edge i0 to the crest ic; the inner rise = h(crest) - h(floor edge)
    const hf = prof[i0].h, hc = prof[ic].h, rise = hc - hf;
    let steep = 0, wsum = 0, wh = 0, mg = 0, A = 0, B = 0, Cc = 0, hA = 0, hB = 0, hC = 0;
    for (let i = i0; i < ic; i++) {
      const dh = Math.max(0, prof[i + 1].h - prof[i].h), g = Math.max(prof[i].g, prof[i + 1].g), mh = (prof[i].h + prof[i + 1].h) / 2 - hf;
      if (g >= 60) { steep += dh; wsum += dh; wh += dh * mh; }
      if (g <= 32) { A += dh; hA += dh * mh; } else if (g <= 50) { B += dh; hB += dh * mh; } else if (g >= 60) { Cc += dh; hC += dh * mh; }
    }
    for (let i = i0; i <= ic; i++) mg = Math.max(mg, prof[i].g);
    const cA = A ? hA / A : 0, cB = B ? hB / B : 0, cC = Cc ? hC / Cc : 0;
    return { a, crestR: prof[ic].r, crestH: hc, rise, elev: ang, maxG: mg, steepShare: rise > 0 ? steep / rise : 0, steepMid: wsum > 0 && rise > 0 ? wh / wsum / rise : NaN,
      zones: A >= 4 && B >= 8 && Cc >= 6 && cA < cB && cB < cC };
  }
}

// W4: a 360 degree panorama ray-cast on the sim grid at 2 m eye height; the share of the rim pixels whose hit point is steeper than 60 degrees.
function panorama(T, res, azStep = .5, elStep = .25, elLo = -6, elHi = 40) {
  const G = (x, z) => T.ground(x, z), shares = [];
  for (const [vx, vz] of res.views) {
    const eye = G(vx, vz) + 2; let rim = 0, steep = 0;
    for (let a = 0; a < 360; a += azStep) {
      const cs = Math.cos(a * Math.PI / 180), sn = Math.sin(a * Math.PI / 180);
      // march once along the azimuth, keeping the running maximum slope: a pixel at elevation e hits the first point whose slope exceeds tan(e)
      let best = -1e9, prev = null;
      const hits = new Map();
      for (let r = 3; r <= 1600; r += r < 300 ? 1.5 : 3) {
        const x = vx + r * cs, z = vz + r * sn, s = (G(x, z) - eye) / r;
        if (s > best) { const lo = Math.max(elLo, Math.atan(best) * 180 / Math.PI), hi = Math.atan(s) * 180 / Math.PI; for (let e = Math.ceil(lo / elStep) * elStep; e <= hi && e <= elHi; e += elStep) { if (!hits.has(e)) hits.set(e, [x, z]); } best = s; }
      }
      for (const [e, [x, z]] of hits) { if (!res.isRim(x, z)) continue; rim++; if (deg(T.grade(x, z)) >= 60) steep++; }
    }
    shares.push(rim ? 100 * steep / rim : 0);
  }
  return { steep60_share_pct_mean: mean(shares), steep60_share_pct_max: Math.max(...shares), per_view: shares.map(v => +v.toFixed(1)) };
}

if (process.argv[1] && /caldera_walls\.mjs$/.test(process.argv[1])) {
  const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
  const T = loadDump(a[0]);
  const out = measure(T, { mode: o('--mode') || 'crater', gapAz: Number(o('--gap-az') ?? 0), gapHalf: Number(o('--gap-half') ?? 15), turn: a.includes('--turn-greybox'), excludeWest: a.includes('--exclude-west'), floorH: o('--floor-h') ? Number(o('--floor-h')) : undefined });
  console.log(JSON.stringify(out, null, 1));
  if (o('--json')) fs.writeFileSync(o('--json'), JSON.stringify(out, null, 1));
}
