// ISL-C round 3, item 2: break the regularity of the crater crown (a fence of equal teeth at equal spacing). Deterministic, run once on caldera_params.json
// (it refuses a second run: params.crater.irregular is set), then recalibrate (caldera_calibrate3.mjs). What it does to the crater's crown loop:
//   - uneven spacing: each interior control point moves along the rim by up to +-3.2 degrees (never closer than 5 degrees to a neighbour);
//   - uneven radius: +-13 m (the crest line wanders, it is not a ring);
//   - uneven height: the crown's rise over the body x 0.70..1.35 (the calibrator then sets its width);
//   - 5 saddles: `dip` 0.76 on the crown AND body point (the crown keeps its angle, the crest dips ~25 %);
//   - 4 buttresses: broad massifs right behind the crown (across 46..70 m, along 90..140 m) so the crown reads as the front of a bigger crag in 4 places.
//   node tools/island/caldera_irregular.mjs [--dry]
import fs from 'node:fs';
const P = 'tools/island/caldera_params.json', prm = JSON.parse(fs.readFileSync(P, 'utf8')), C = prm.crater;
if (C.irregular) { console.log('already applied'); process.exit(0); }
let s = 20261220; const rnd = () => { s = (s * 1664525 + 1013904223) >>> 0; return s / 4294967296 * 2 - 1; };
const body = C.body.pts, bh = az => { const e = body.map(p => [p[0], p[3]]); e.push([e[0][0] + 360, e[0][1]]); for (let i = 0; i + 1 < e.length; i++) if (e[i][0] <= az && az <= e[i + 1][0]) return e[i][1] + (e[i + 1][1] - e[i][1]) * (az - e[i][0]) / (e[i + 1][0] - e[i][0]); return e[0][1]; };
const pts = C.crown.pts, n = pts.length, saddles = new Set([2, 6, 12, 19, 26]);
for (let i = 1; i < n - 1; i++) {
  const p = pts[i], lo = pts[i - 1][0] + 5, hi = pts[i + 1][0] - 5;
  p[0] = +Math.min(hi, Math.max(lo, p[0] + rnd() * 3.2)).toFixed(1); p[1] = +(p[1] + rnd() * 13).toFixed(1);
  const b = bh(p[0]), rise = p[3] - b; p[3] = +(b + rise * (1.025 + .325 * rnd())).toFixed(2);
}
for (const i of saddles) { pts[i][4] = .76; }
for (const bp of body) { const near = [...saddles].find(i => Math.abs(pts[i][0] - bp[0]) < 12); if (near !== undefined) bp[4] = .76; }
C.buttress = [[62, 70, 110], [118, 56, 96], [201, 64, 130], [262, 48, 100]].map(([az, across, along], k) => { const near = pts.reduce((b, q) => Math.abs(q[0] - az) < Math.abs(b[0] - az) ? q : b); return { az: near[0], R: +(near[1] + 20 + 4 * k).toFixed(1), across, along, h: +(near[3] * (.82 + .03 * k)).toFixed(1), skew: [5, -7, 3, -4][k] }; });
C.irregular = true;
console.log('saddles at', [...saddles].map(i => pts[i][0]), '\nbuttresses', JSON.stringify(C.buttress));
if (!process.argv.includes('--dry')) fs.writeFileSync(P, JSON.stringify(prm, null, 1) + '\n');
