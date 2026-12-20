// ISL-C round 2: STARTING VALUES for the caldera part of tools/island/caldera_params.json (docs/briefs/isl-c2.md step 4). One-off generator; after it runs the
// JSON is the home of the numbers and caldera_calibrate.mjs turns the per-point h and hw. Irregular on purpose (seeded, no constant offsets).
//   node tools/island/caldera_seed_params.mjs > build/isl-c2/caldera_draft.json     then merge into caldera_params.json under "caldera"
// Why these formulas (the evaluator, core/src/terrain_layouts.inc): a range crest is pk (1-q)^2 (1+q/2), q = distance / hw: a cusp of slope 1.5 pk / hw. The sim reads
// peaks x 1.3 x mod 0.8 x detail ~1.1, so about 1.1 x h. The crown (narrow, tall) shows over the body only within d* = delta / (1.5 (pkc/wc - pkb/wb)).
//   hold crown:      pk/w ~ 2.4 -> hw = 0.45 h  (72 to 76 degrees)       climbable crux: pk/w ~ 0.95 -> hw = 1.15 h, small delta (55 degrees)
let seed = 20261220; const rnd = () => (seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296, jit = (a, b) => a + (b - a) * rnd();
const ell = az => { const t = az * Math.PI / 180; return 1 / Math.sqrt((Math.cos(t) / 1000) ** 2 + (Math.sin(t) / 900) ** 2); };
const norm = a => ((a + 180) % 360 + 360) % 360 - 180;
const sectors = [{ name: 'north', az: -92 }, { name: 'east', az: -8 }, { name: 'south', az: 96 }], half = 6.5;
const inSector = az => sectors.find(s => Math.abs(norm(az - s.az)) <= half);
const near = az => Math.min(...sectors.map(s => Math.abs(norm(az - s.az))));
// crest height target (m abs): highest in the north, irregular
const crest = az => 300 - 40 * Math.sin(az * Math.PI / 180) + jit(-14, 14) - (Math.abs(az) > 150 ? 0 : 0);
const body = [], R = {}, H = {}, HW = {};
for (let az = -172; az <= 172; az += 15) {
  const a = az + jit(-3, 3), r = ell(a) + jit(-70, 70) * (rnd() < .5 ? 1 : .5);
  // a climbable sector sits on a LOWER, gentler stretch of the crest (body slope about 1.65 N h / hw must stay near 0.55, or the crux is 100 m of rise: measured)
  const bump = (() => { const u = Math.max(0, Math.min(1, (24 - near(a)) / 16)); return u * u * (3 - 2 * u); })();
  const h = (crest(a) - 122) / 1.10 * (1 - .36 * bump), hw = Math.min(400, Math.max(250, (2.0 * h + jit(-25, 25)) * (1 + .6 * bump)));
  body.push([+a.toFixed(1), +r.toFixed(0), +hw.toFixed(0), +h.toFixed(1)]);
}
const interp = (az, i) => { const e = body.map(p => [p[0], p[i]]); for (let k = 0; k + 1 < e.length; k++) if (e[k][0] <= az && az <= e[k + 1][0]) return e[k][1] + (e[k + 1][1] - e[k][1]) * (az - e[k][0]) / (e[k + 1][0] - e[k][0]); return az < e[0][0] ? e[0][1] : e[e.length - 1][1]; };
const crown = [];
for (let az = -172; az <= 172;) {
  const s = near(az), step = s < half + 9 ? 2.2 : jit(4.6, 6.2);
  const a = +az.toFixed(1), r = interp(a, 1) + jit(-2, 2), hb = interp(a, 3);
  // blend from the hold crown to the climbable crux over 9 degrees either side
  const u = Math.max(0, Math.min(1, (half + 4 - s) / 4)), t = u * u * (3 - 2 * u);
  const delta = (1 - t) * jit(24, 36) + t * jit(8, 11), hc = hb + delta;
  const hw = (1 - t) * .45 * hc + t * 1.15 * hc;
  crown.push([a, +r.toFixed(1), +hw.toFixed(1), +hc.toFixed(1)]);
  az += step;
}
const summits = [-128, -62, -24, 38, 74, 120, 150].map((az, i) => { const R0 = ell(az) + 90 + jit(0, 60), top = 335 + jit(-30, 25) - 40 * Math.sin(az * Math.PI / 180); return { az, R: +R0.toFixed(0), across: +jit(120, 210).toFixed(0), along: +jit(210, 380).toFixed(0), h: +((top + 30 - 122) / 1.38).toFixed(0), skew: +jit(-12, 12).toFixed(0) }; });
const ribs = [-152, -121, -66, -33, 22, 58, 128, 151].map(az => { const hb = interp(az, 3), r = interp(az, 1); return { az, r0: +(r - jit(380, 460)).toFixed(0), r1: +(r - jit(50, 90)).toFixed(0), hw: +jit(60, 110).toFixed(0), h0: +jit(14, 26).toFixed(0), h1: +(hb * jit(.72, .9)).toFixed(0), bend: +jit(-6, 6).toFixed(0), k: 350 }; });
const out = {
  centre: [250, 50], radii: [1000, 900],
  body: { k: 120, pts: body }, crown: { pts: crown }, summits, ribs,
  sectors: sectors.map(s => ({ name: s.name, kind: 'climb', az: s.az, half })),
  floors: [
    { name: 'Collapse floor N', x: 330, y: -560, R: 160, cliff: 80, top: 104 },
    { name: 'Collapse floor NE', x: 800, y: -380, R: 140, cliff: 70, top: 98 },
    { name: 'Collapse floor S', x: 200, y: 600, R: 170, cliff: 85, top: 100 },
    { name: 'Collapse floor SE', x: 905, y: 655, R: 115, cliff: 60, top: 92 },
    { name: 'Collapse floor W', x: -540, y: 300, R: 110, cliff: 62, top: 112 },
  ],
  lake: [{ x: 650, y: 450, flat: 90, cliff: 70, top: 72 }, { x: 712, y: 522, flat: 58, cliff: 60, top: 70 }, { x: 590, y: 408, flat: 44, cliff: 52, top: 74 }],
  volcano: { x: -1010, y: 130, reach: 600, h: 480 },
  foothills: { x: -860, y: 120, across: 300, along: 430, axis: 12, h: 150 },
  plug: { x: 770, y: 5, across: 58, along: 96, axis: 38, h: 86 },
  channels: {
    spillway: [[290, 8, 7, 91.5], [346, 44, 8, 91], [404, 122, 8.5, 90], [466, 178, 9, 89], [528, 268, 9, 88], [586, 336, 9, 87], [622, 410, 9, 85.5], [650, 448, 9, 85]],
    spillway_wall: 14,
    falls: [[650, 450, 85], [790, 428, 85], [900, 408, 85], [1010, 392, 85], [1120, 352, 85], [1236, 322, 85], [1312, 306, 85], [1352, 300, 25]], falls_wall: 22,
  },
  marks: [{ name: 'Plug', kind: 'spire', x: 770, y: 5 }, { name: 'Lava-tube mouth', kind: 'cave', x: 300, y: -550 }, { name: 'Fumarole flat', kind: 'fumarole', x: -350, y: 350 },
    { name: 'Falls slot', kind: 'falls', x: 1240, y: 320 }, { name: 'Lake', kind: 'lake', x: 650, y: 450 }],
};
console.log(JSON.stringify(out, null, 1));
