// ISL-C round 2 step 5: calibrate every crown control point on the ONE terrain.  Runs the real pipeline (caldera_pipe.mjs), measures each crown
// control point's sector as the sim reads it, and adjusts that point's h and hw proportionally (the crown's cusp slope is about 1.5 h / hw):
//   hold sectors:      the steepest cell on every downhill line must be >= hold_deg + margin (72 + .5; aim 74)
//   climbable sectors: the steepest cell on every downhill line must be inside wall_band_deg (aim: its middle)
// Stops when every point meets its row or after --iters iterations (25). Writes the per-point numbers and the iteration log.
//   node tools/island/caldera_calibrate.mjs [--only crater|caldera] [--iters 25] [--log file] [--write]
import fs from 'node:fs';
import { readAll, run } from './caldera_pipe.mjs';
import { loadDump, deg } from './terrain_dump.mjs';

const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
const only = o('--only'), ITERS = Number(o('--iters') ?? 25), logPath = o('--log');
const all = readAll(), { params, gates } = all, hold = gates.hold_deg, aim = hold + 2, [bLo, bHi] = gates.wall_band_deg, bMid = (bLo + bHi) / 2;
const log = []; const say = s => { console.log(s); log.push(s); };
const norm = x => ((x + 180) % 360 + 360) % 360 - 180;
const pct = (v, p) => { const s = [...v].sort((x, y) => x - y); return s[Math.min(s.length - 1, Math.floor(p * s.length))]; };

function interp(pts, az, idx) {   // linear in azimuth over the loop's own body points; the domain is [-180,180) for the caldera and [0,360) for the crater
  const neg = pts[0][0] < 0, e = pts.map(p => [p[0], p[idx]]); e.push([e[0][0] + 360, e[0][1]]);
  az = neg ? ((az + 180) % 360 + 360) % 360 - 180 : ((az % 360) + 360) % 360;
  for (let i = 0; i + 1 < e.length; i++) if (e[i][0] <= az && az <= e[i + 1][0]) return e[i][1] + (e[i + 1][1] - e[i][1]) * (az - e[i][0]) / (e[i + 1][0] - e[i][0]);
  return e[e.length - 2][1] + (e[0][1] - e[e.length - 2][1]) * (az - e[e.length - 2][0]) / (e[0][0] + 360 - e[e.length - 2][0]);
}

// the windows of a loop's crown points: [mid to the previous point, mid to the next], in degrees (the seam's two end points get half windows)
function windows(pts) { return pts.map((p, k) => { const az = p[0], lo = k > 0 ? az + norm(pts[k - 1][0] - az) / 2 : az, hi = k + 1 < pts.length ? az + norm(pts[k + 1][0] - az) / 2 : az; return [lo, hi]; }); }

// ---- crater: steepest cell within the crown's strip on rays from the nest ----------------------------------------------------------
function craterMeasure(T) {
  const pts = params.crater.crown.pts, W = windows(pts), res = [];
  for (const [k, p] of pts.entries()) {
    const vals = [], [lo, hi] = W[k];
    for (let d = Math.ceil(lo * 2) / 2; d <= hi; d += .5) {
      const cs = Math.cos(d * Math.PI / 180), sn = Math.sin(d * Math.PI / 180);
      let mg = 0; for (let r = p[1] - 30; r <= p[1] + 30; r += .5) mg = Math.max(mg, deg(T.grade(r * cs, r * sn)));
      vals.push(mg);
    }
    res.push({ k, az: p[0], kind: 'hold', min: Math.min(...vals), p10: pct(vals, .1), med: pct(vals, .5), p90: pct(vals, .9) });
  }
  return res;
}
// ---- caldera: rays from the caldera centre; the crest of a ray is its first local maximum (the crown), the strip is the 40 m below it --------
function caldMeasure(T) {
  const K = params.caldera, c = K.centre, pts = K.crown.pts, W = windows(pts), res = [];
  for (const [k, p] of pts.entries()) {
    const sec = K.sectors.find(s => Math.abs(norm(p[0] - s.az)) <= s.half + 1.2), vals = [], cru = [], [lo, hi] = W[k], west = Math.abs(p[0]) > 150;
    for (let d = Math.ceil(lo * 2) / 2; d <= hi; d += .5) {
      const cs = Math.cos(d * Math.PI / 180), sn = Math.sin(d * Math.PI / 180), G = r => T.ground(c[0] + r * cs, c[1] + r * sn), GR = r => deg(T.grade(c[0] + r * cs, c[1] + r * sn));
      let rc;
      if (west) rc = p[1];
      else { let run = -1e9, ra = 0; for (let r = p[1] - 300; r <= p[1] + 140; r += 1) { const h = G(r); if (h > run) { run = h; ra = r; } else if (h < run - 6 && run - G(p[1] - 300) > 40) break; } rc = ra; }
      let mg = 0; const lim = west ? 55 : 40;
      for (let r = rc - lim; r <= rc + (west ? 55 : 2); r += 1) { const g = GR(r); mg = Math.max(mg, g); if (g >= 52) cru.push(g); }
      vals.push(mg);
    }
    res.push({ k, az: p[0], kind: sec ? 'climb' : 'hold', sector: sec?.name, min: Math.min(...vals), max: Math.max(...vals), p10: pct(vals, .1), med: pct(vals, .5), p90: pct(vals, .9), cruxIn: cru.length ? cru.filter(g => g >= bLo - .5 && g <= bHi + .5).length / cru.length : 0 });
  }
  return res;
}
const bodyH = (loop, az) => interp(params[loop].body.pts, az, 3);
function adjust(loop, m, limits) {
  const pts = params[loop].crown.pts;
  for (const x of m) {
    const P = pts[x.k]; let f;
    if (x.kind === 'hold') { if (x.min >= hold + .5 && x.p10 >= aim - 1) continue; f = Math.tan(Math.min(x.min + 2, x.p10) * Math.PI / 180) / Math.tan(aim * Math.PI / 180); }
    else {   // a crux: the flood needs every line over the plain hold (min >= 52.8) and the claws need some lines under their climb (p10 <= 57.2)
      if (x.min >= 52.8 && x.p10 <= 57.2 && x.med >= 54 && x.med <= 57.5) continue;
      const f1 = Math.tan(x.med * Math.PI / 180) / Math.tan(bMid * Math.PI / 180), f2 = Math.tan((x.min + 2) * Math.PI / 180) / Math.tan(53.5 * Math.PI / 180);
      f = x.min < 52.8 ? Math.min(f1, f2) : f1;
    }
    f = Math.min(1.15, Math.max(.85, f));
    const bh = bodyH(loop, P[0]);
    if (x.kind === 'hold') {   // steepen: narrow the crown to hw_min, then raise it to the rise cap
      let hw = Math.min(330, P[2] * f); if (hw < limits.hw_min) { hw = limits.hw_min; if (P[3] - bh < limits.rise_max) P[3] += loop === 'crater' ? 1.5 : 3; }
      P[2] = +hw.toFixed(2); P[3] = +Math.min(P[3], bh + limits.rise_max).toFixed(2);
    } else { P[2] = +Math.min(330, Math.max(60, P[2] * f)).toFixed(2); }   // a crux: only the width turns
  }
}
const lim = { crater: { hw_min: params.crater.calib?.hw_min ?? 15, rise_max: params.crater.calib?.rise_max ?? 28 }, caldera: { hw_min: params.caldera?.calib?.hw_min ?? 40, rise_max: params.caldera?.calib?.rise_max ?? 44 } };
const inGapSec = x => x.az < 18 || x.az > 345;
for (let it = 0; it <= ITERS; it++) {
  // the crowns and the crux are PROTECT-held to +-0.5 m of the authored (shape) height, so the shape dump (no erosion, 4 s) measures them; --full measures the real pipeline (45 s)
  const full = a.includes('--full'), r = run(all, 'build/isl-c2/cal', { only: only === 'crater' ? 'crater' : undefined, noFull: !full }), T = loadDump(full ? r.full : r.shape);
  const mc = only === 'caldera' ? [] : craterMeasure(T).filter(x => !inGapSec(x)), md = (only === 'crater' || !params.caldera) ? [] : caldMeasure(T);
  const badC = mc.filter(x => x.min < hold + .5), badD = md.filter(x => x.kind === 'hold' ? x.min < hold + .5 : !(x.min >= 52.8 && x.p10 <= 57.2 && x.med >= 54 && x.med <= 57.5));
  say(`iter ${it}: crater points under ${hold}: ${badC.length}/${mc.length}; caldera points off their row: ${badD.length}/${md.length} (hold ${md.filter(x => x.kind === 'hold').length}, climb ${md.filter(x => x.kind === 'climb').length})`);
  if (md.length) say('  caldera ' + md.map(x => `${x.az}${x.kind === 'climb' ? 'c' : ''}:${x.min.toFixed(0)}${x.kind === 'climb' ? '/' + x.med.toFixed(0) + '/' + x.max.toFixed(0) : ''}`).join(' '));
  if (mc.length) say('  crater ' + mc.map(x => `${x.az.toFixed(0)}:${x.min.toFixed(0)}`).join(' '));
  if ((!badC.length && !badD.length) || it === ITERS) { if (it === ITERS) say('stopped at the iteration limit'); break; }
  if (mc.length) adjust('crater', mc, lim.crater);
  if (md.length) adjust('caldera', md, lim.caldera);
  if (a.includes('--write')) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');   // keep progress if the run is stopped
}
say('crater crown (az, R, hw, h): ' + JSON.stringify(params.crater.crown.pts));
if (params.caldera) say('caldera crown (az, R, hw, h): ' + JSON.stringify(params.caldera.crown.pts));
if (logPath) fs.writeFileSync(logPath, log.join('\n') + '\n');
if (a.includes('--write')) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');
