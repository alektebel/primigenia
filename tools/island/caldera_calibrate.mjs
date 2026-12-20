// ISL-C round 2 step 5: calibrate every crown control point on the ONE terrain.  Runs the real pipeline (caldera_pipe.mjs), measures each crown
// control point's sector as the sim reads it (the steepest cell per downhill line), and adjusts that point's h and hw proportionally
// (slope of the crown cusp is about 1.5 h / hw). Stops when every sector meets its row or after --iters iterations (25).
//   node tools/island/caldera_calibrate.mjs [--only crater] [--iters 25] [--log docs/evidence/island/isl-c2/calibration.txt] [--write]
// --write stores the calibrated per-point numbers in tools/island/caldera_params.json.
import fs from 'node:fs';
import { readAll, run } from './caldera_pipe.mjs';
import { loadDump, deg } from './terrain_dump.mjs';

const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
const only = o('--only'), ITERS = Number(o('--iters') ?? 25), logPath = o('--log');
const all = readAll(), { params, gates } = all, hold = gates.hold_deg, aim = hold + 2;
const log = []; const say = s => { console.log(s); log.push(s); };
const angDiff = (x, y) => ((x - y + 540) % 360) - 180;

// ---- the crater: crown points [az, R, hw, h, dip] ------------------------------------------------------------------------------
function craterMeasure(T) {
  const C = params.crater, pts = C.crown.pts, res = [];
  for (let k = 0; k < pts.length; k++) {
    const az = pts[k][0], prev = pts[(k + pts.length - 1) % pts.length][0], next = pts[(k + 1) % pts.length][0];
    const lo = az + angDiff(prev, az) / 2, hi = az + angDiff(next, az) / 2;
    const vals = [];
    for (let d = Math.ceil(lo); d <= Math.floor(hi); d += .5) {
      const cs = Math.cos(d * Math.PI / 180), sn = Math.sin(d * Math.PI / 180);
      const R = pts[k][1];
      let mg = 0; for (let r = R - 30; r <= R + 30; r += .5) mg = Math.max(mg, deg(T.grade(r * cs, r * sn)));
      vals.push(mg);
    }
    vals.sort((x, y) => x - y);
    res.push({ k, az, p10: vals[Math.floor(vals.length * .1)], min: vals[0], med: vals[Math.floor(vals.length / 2)] });
  }
  return res;
}
const pointsOf = () => params.crater;
for (let it = 0; it <= ITERS; it++) {
  const r = run(all, 'build/isl-c2/cal', { only });
  const T = loadDump(r.full), m = craterMeasure(T);
  const bad = m.filter(x => x.min < hold + .5 && !(x.az < 18 || x.az > 345));
  say(`iter ${it}: crown points below hold ${hold}: ${bad.length}/${m.length}   min ${m.map(x => x.min.toFixed(0)).join(' ')}`);
  if (!bad.length || it === ITERS) break;
  for (const x of m) {
    const P = pointsOf().crown.pts[x.k], miss = aim - x.p10;
    if (x.min >= hold + .5 && x.p10 >= aim - 1) continue;
    // proportional: slope about 1.5 h / hw  =>  scale hw by tan(aim)/tan(measured) of the 10th percentile; cap the step
    const f = Math.min(1.15, Math.max(.85, Math.tan(x.p10 * Math.PI / 180) / Math.tan(aim * Math.PI / 180)));
    // the crown's hw (index 2) shrinks to steepen (floor 17 m); at the floor, h (index 3) rises (the rise over the body stays <= 25)
    const body = params.crater.body.pts[x.k];
    let hw = P[2] * f; if (hw < 17) { hw = 17; if (P[3] - body[3] < 25) P[3] += 1.5; }
    P[2] = +hw.toFixed(2); P[3] = +Math.min(P[3], body[3] + 25).toFixed(2);
  }
}
say('final crown points: ' + JSON.stringify(params.crater.crown.pts));
if (logPath) fs.writeFileSync(logPath, log.join('\n') + '\n');
if (a.includes('--write')) fs.writeFileSync('tools/island/caldera_params.json', JSON.stringify(params, null, 1) + '\n');
