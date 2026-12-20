// ISL-C round 2 step 10: what the player sees, on the ONE terrain (sim ground, 3.125 m grid, eye 1.7 m).
//   node tools/island/caldera_sight.mjs dump [--plug x,z] [--json]
//  * the plug summit from the nest and from the Pass guard (through the narrows); hidden from >= 70 % of the crater's inner foot (r 172, every degree)
//  * the caldera crest shows from the nest through at least 2 saddles (A154, half-seen): the crown loop sampled every 20 m, visible arcs counted
//  * no window edge or void shows from the crater floor or the caldera floor: no ray looking down (elevation < 0) leaves the window without a hit
import fs from 'node:fs';
import { loadDump } from './terrain_dump.mjs';
const a = process.argv.slice(2), T = loadDump(a[0]);
const pi = a.indexOf('--plug'), [px, pz] = pi > 0 ? a[pi + 1].split(',').map(Number) : [770, 5];
const top = T.ground(px, pz), eye = 1.7;
const sees = (x, z, tx = px, tz = pz, th = top, skip = 30) => {
  const h0 = T.ground(x, z) + eye, d = Math.hypot(tx - x, tz - z), n = Math.ceil(d / 2);
  for (let i = 1; i < n; i++) { const t = i / n, hx = x + (tx - x) * t, hz = z + (tz - z) * t; if (Math.hypot(tx - hx, tz - hz) < skip) break; if (T.ground(hx, hz) > h0 + (th - h0) * t) return false; }
  return true;
};
const out = { plug_top_m: +top.toFixed(1), from_nest: sees(0, 0), from_pass_guard: sees(174, 5), from_gap_mouth: sees(285, 0) };
let hidden = 0; for (let d = 0; d < 360; d++) { const r = d * Math.PI / 180; if (!sees(Math.cos(r) * 172, Math.sin(r) * 172)) hidden++; }
out.hidden_from_inner_foot_pct = +(100 * hidden / 360).toFixed(1);
// the caldera crest through the saddles: crown loop points of tools/island/caldera_params.json, polyline sampled every 20 m
const prm = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8')).caldera, c = prm.centre;
const poly = prm.crown.pts.map(([az, R]) => [c[0] + R * Math.cos(az * Math.PI / 180), c[1] + R * Math.sin(az * Math.PI / 180)]);
const vis = []; for (let i = 0; i + 1 < poly.length; i++) { const [x0, z0] = poly[i], [x1, z1] = poly[i + 1], L = Math.hypot(x1 - x0, z1 - z0), m = Math.max(1, Math.round(L / 20));
  for (let k = 0; k < m; k++) { const x = x0 + (x1 - x0) * k / m, z = z0 + (z1 - z0) * k / m; if (Math.hypot(x, z) < 450) continue; vis.push([x, z, sees(0, 0, x, z, T.ground(x, z) + 2, 0)]); } }
let arcs = 0, prev = false, visCount = 0; for (const [, , v] of vis) { if (v && !prev) arcs++; prev = v; if (v) visCount++; }
out.caldera_crest_seen_from_nest = { visible_samples: visCount, of: vis.length, arcs, saddles_ok: arcs >= 2 };
// no void: rays looking down that leave the window without a hit
const half = T.half - 20, leaks = [];
const views = [[0, 0], [150, 0], [-150, 0], [0, 150], [0, -150], [700, 120], [520, -330], [520, 430], [-300, -300], [250, 50]];
for (const [vx, vz] of views) { let bad = 0; const e0 = T.ground(vx, vz) + eye;
  for (let az = 0; az < 360; az += 2) { const cs = Math.cos(az * Math.PI / 180), sn = Math.sin(az * Math.PI / 180);
    for (let el = -4; el < 0; el += 1) { const tn = Math.tan(el * Math.PI / 180); let hit = false;
      for (let r = 4; r < 4600; r += r < 200 ? 2 : 6) { const x = vx + r * cs, z = vz + r * sn; if (Math.abs(x) > half || Math.abs(z) > half) break; if (T.ground(x, z) >= e0 + r * tn) { hit = true; break; } }
      if (!hit) { bad++; break; } } }
  leaks.push({ view: [vx, vz], azimuths_leaking: bad }); }
out.void_check_looking_down = { views: leaks, ok: leaks.every(l => l.azimuths_leaking === 0) };
console.log(JSON.stringify(out));
if (a.includes('--json')) fs.writeFileSync(a[a.indexOf('--json') + 1], JSON.stringify(out, null, 1));
