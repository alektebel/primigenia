// ISL-C round 3, item 1: calibrate every crown control point against the FINAL eroded terrain, with the flood's own number.
// Each iteration: real pipeline (masks, erosion, PROTECT) -> final dump -> edge table -> bottleneck map (caldera_bottleneck.mjs).
//   hold points      : the smallest grip that reaches the crest in the point's azimuth window must be >= --goal (default 73)
//   climbable crux   : the same number must be inside [--crux-lo, --crux-hi] (default 55.0, 56.6): above the plain body (51.6 + margin), below the clawed climb
//   crater           : the sealed-gap exit bottleneck per azimuth, the same goal
// Each point's hw (and h when hw is at its floor) moves proportionally to tan(goal)/tan(measured). Progress is written with --write.
//   node tools/island/caldera_calibrate3.mjs [--iters 25] [--goal 73] [--ok 72.2] [--log f] [--write] [--hw-min-c 12] [--rise-c 40] [--hw-min-k 14] [--rise-k 56]
import fs from 'node:fs';
import { readAll, run } from './caldera_pipe.mjs';
import { loadDump } from './terrain_dump.mjs';
import { edgeTable, bottleneck, crestByAz, craterByAz, azIdx } from './caldera_bottleneck.mjs';

const a = process.argv.slice(2), o = (k, d) => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : d; };
const ITERS = Number(o('--iters', 25)), GOAL = Number(o('--goal', 73)), OK = Number(o('--ok', 71)), LO = Number(o('--crux-lo', 54.0)), HI = Number(o('--crux-hi', 55.3)), logPath = o('--log');
const LIM = { crater: { hw_min: Number(o('--hw-min-c', 10)), rise_max: Number(o('--rise-c', 48)) }, caldera: { hw_min: Number(o('--hw-min-k', 12)), rise_max: Number(o('--rise-k', 60)) } };
const all = readAll(), { params } = all, log = [], say = s => { console.log(s); log.push(s); };
const norm = x => ((x + 180) % 360 + 360) % 360 - 180, tan = d => Math.tan(d * Math.PI / 180);
function interp(pts, az, idx) {
  const neg = pts[0][0] < 0, e = pts.map(p => [p[0], p[idx]]); e.push([e[0][0] + 360, e[0][1]]);
  az = neg ? norm(az) : ((az % 360) + 360) % 360;
  for (let i = 0; i + 1 < e.length; i++) if (e[i][0] <= az && az <= e[i + 1][0]) return e[i][1] + (e[i + 1][1] - e[i][1]) * (az - e[i][0]) / (e[i + 1][0] - e[i][0]);
  return e[e.length - 2][1];
}
const windows = pts => pts.map((p, k) => { const az = p[0], lo = k > 0 ? az + norm(pts[k - 1][0] - az) / 2 : az, hi = k + 1 < pts.length ? az + norm(pts[k + 1][0] - az) / 2 : az; return [lo, hi]; });

function measureCaldera(c) {
  const K = params.caldera, pts = K.crown.pts, W = windows(pts);
  return pts.map((p, k) => {
    const sec = K.sectors.find(s => Math.abs(norm(p[0] - s.az)) <= s.half + 1.2); let v = Infinity;
    for (let d = Math.ceil(W[k][0] * 2) / 2; d <= W[k][1]; d += .5) v = Math.min(v, c.out[azIdx(d)]);
    return { loop: 'caldera', k, az: p[0], kind: sec ? 'climb' : 'hold', sector: sec?.name, v: v === Infinity ? 90 : v };
  });
}
function measureCrater(cr) {
  const pts = params.crater.crown.pts, W = windows(pts);
  return pts.map((p, k) => {
    let v = Infinity; for (let d = Math.floor(W[k][0]); d <= Math.ceil(W[k][1]); d++) v = Math.min(v, cr[((d % 360) + 360) % 360]);
    return { k, az: p[0], kind: 'hold', v: v === Infinity ? 90 : v };
  });
}
const OKK = Number(o('--ok-k', 62));
const good = x => x.kind === 'hold' ? x.v >= (x.loop === 'caldera' ? OKK : OK) : (x.v >= LO && x.v <= HI);
// a crown that is at its narrowest and tallest and still leaks sits on a body that is already as high as the crown: lower the body there (the crest keeps its
// height through the crown, the cliff above the body grows). Body points inside a climbable sector are left alone; none goes under BODY_MIN of its first value.
const CAP = new Map(), BODY0 = new Map(), BODY_MIN = Number(o('--body-min', .6)), BODY_STEP = Number(o('--body-step', .94));
function lowerBody(loop, az) {
  const body = params[loop].body.pts, sec = params[loop].sectors || [];
  const near = [...body.keys()].sort((i, j) => Math.abs(norm(body[i][0] - az)) - Math.abs(norm(body[j][0] - az))).slice(0, 1);
  for (const i of near) {
    if (sec.some(s => Math.abs(norm(body[i][0] - s.az)) <= s.half + 9)) continue;
    const key = loop + i; if (!BODY0.has(key)) BODY0.set(key, body[i][3]);
    body[i][3] = +Math.max(BODY0.get(key) * BODY_MIN, body[i][3] * BODY_STEP).toFixed(2);
  }
}
function adjust(loop, m) {
  const pts = params[loop].crown.pts, L = LIM[loop]; let stuck = 0;
  for (const x of m) {
    if (good(x)) continue; const P = pts[x.k], bh = interp(params[loop].body.pts, P[0], 3), v = Math.max(20, x.v), rise = P[3] - bh;
    if (x.kind === 'hold') {
      if (v > GOAL + 6) continue;
      const R = Math.min(1.5, Math.max(1, tan(GOAL) / tan(v))); let hw = P[2] / R ** 1.2;
      if (hw < L.hw_min) { hw = L.hw_min; const cap = CAP.get(loop + x.k) ?? L.rise_max; if (rise < cap - .05) P[3] = +(bh + Math.min(cap, rise * Math.min(1.3, R))).toFixed(2); else { stuck++; lowerBody(loop, P[0]); CAP.set(loop + x.k, (CAP.get(loop + x.k) ?? L.rise_max) + 6); P[3] = +(P[3] + 6).toFixed(2); } }
      P[2] = +Math.min(330, hw).toFixed(2);
    } else {
      const mid = (LO + HI) / 2, r = (tan(mid) / tan(v)) ** 1.1, rr = Math.min(1.5, Math.max(1 / 1.5, r));
      let hw = P[2] / rr; if (hw < 30) { hw = 30; if (rr > 1 && rise < L.rise_max - .05) P[3] = +(bh + Math.min(L.rise_max, rise * Math.min(1.3, rr))).toFixed(2); else stuck++; }
      if (rr < 1 && P[2] >= 150) P[3] = +(bh + Math.max(6, rise * Math.max(.75, rr))).toFixed(2);   // too steep with a wide crown already: lower the crown's rise instead
      P[2] = +Math.min(330, hw).toFixed(2);
    }
  }
  return stuck;
}
const fmt = m => m.map(x => `${x.az.toFixed(0)}${x.kind === 'climb' ? 'c' : ''}:${x.v.toFixed(0)}`).join(' ');
for (let it = 0; it <= ITERS; it++) {
  const r = run(all, 'build/isl-c3/cal', {}), T = loadDump(r.full), EG = edgeTable(T);
  const open = bottleneck(T, EG, {}), seal = bottleneck(T, EG, { sealed: true });
  const md = measureCaldera(crestByAz(T, open)), mc = measureCrater(craterByAz(T, seal));
  const badD = md.filter(x => !good(x)), badC = mc.filter(x => !good(x));
  const min = (m, kind) => Math.min(...m.filter(x => x.kind === kind).map(x => x.v));
  say(`iter ${it}: crater under ${OK}: ${badC.length}/${mc.length} (min ${min(mc, 'hold').toFixed(1)}); caldera off row: ${badD.length}/${md.length} (hold min ${min(md, 'hold').toFixed(1)}; crux ${md.filter(x => x.kind === 'climb').map(x => x.v.toFixed(0)).join(' ')})`);
  say('  crater ' + fmt(mc)); say('  caldera ' + fmt(md));
  if (a.includes('--write') && it > 0) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');
  if ((!badC.length && !badD.length) || it === ITERS) { if (it === ITERS) say('stopped at the iteration limit'); break; }
  const s = adjust('crater', mc) + adjust('caldera', md); if (s) say(`  ${s} points at their limits`);
  if (a.includes('--write')) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');
  if (logPath) fs.writeFileSync(logPath, log.join('\n') + '\n');
}
say('crater crown: ' + JSON.stringify(params.crater.crown.pts)); say('caldera crown: ' + JSON.stringify(params.caldera.crown.pts));
if (logPath) fs.writeFileSync(logPath, log.join('\n') + '\n');
if (a.includes('--write')) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');
