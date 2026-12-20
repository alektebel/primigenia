// ISL-C step 8: what the player sees. The plug's summit from the nest and from the Pass guard, and the share of the crater's inner foot
// (r = 172 m, every degree; the last 30 m before the summit are the plug's own body and are skipped) from which it is hidden (target: hidden from >= 70 %). Eye 1.7 m above the ground; sim ground (3.125 m grid).
//   node tools/island/caldera_sight.mjs dump [--plug x,z] [--json]
import fs from 'node:fs';
import { loadDump } from './terrain_dump.mjs';
const a = process.argv.slice(2), T = loadDump(a[0]);
const pi = a.indexOf('--plug'), [px, pz] = pi > 0 ? a[pi + 1].split(',').map(Number) : [770, 5];
const top = T.ground(px, pz), eye = 1.7;
const sees = (x, z) => {
  const h0 = T.ground(x, z) + eye, d = Math.hypot(px - x, pz - z), n = Math.ceil(d / 2);
  for (let i = 1; i < n; i++) { const t = i / n, hx = x + (px - x) * t, hz = z + (pz - z) * t; if (Math.hypot(px - hx, pz - hz) < 30) break; if (T.ground(hx, hz) > h0 + (top - h0) * t) return false; }
  return true;
};
const out = { plug_top_m: +top.toFixed(1), from_nest: sees(0, 0), from_pass_guard: sees(174, 5), from_gap_mouth: sees(285, 0) };
let hidden = 0; for (let d = 0; d < 360; d++) { const r = d * Math.PI / 180; if (!sees(Math.cos(r) * 172, Math.sin(r) * 172)) hidden++; }
out.hidden_from_inner_foot_pct = +(100 * hidden / 360).toFixed(1);
console.log(JSON.stringify(out));
