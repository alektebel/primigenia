// ISL-C round 2 (docs/briefs/isl-c2.md): the crater rim and the caldera wall as mountains. Writes data/islands/caldera.island.json
// from caldera.prologue.json (derived from greybox), caldera.gates.json and tools/island/caldera_params.json.
//   node tools/island/caldera_rim.mjs [--masks file.json] [--out file.json] [--only crater]
// Everything here is DATA for the existing island evaluator (core/src/terrain_layouts.inc): RANGE spline loops (a wide "body" and a narrow, tall
// "crown" on its crest; the crown is what the sim reads as the steep band that holds a body), MASSIF summits, short RANGE ribs, CHANNEL
// notches and spillway, and plateaus only where a flat is right (floors, lava fronts, the gap's buttresses). No plateau forms a rim landform.
// Units: metres here; the file stores scale_pm 100 design units (positions and widths x100), heights in cm, as greybox does.
// Everything the evaluator does to a range: pk * (1-q)^2 (1+q/2) with q = distance / hw; peaks x1.3 x (0.4 + 0.6 detail noise); a plateau
// suppresses every range inside its flat radius + two cliff widths (that is why the rim has no plateau).
import fs from 'node:fs';
const M = 100;                                              // metres -> file units
const q = v => Math.round(v * M);
const rad = d => d * Math.PI / 180;
const polar = (c, az, r) => [c[0] + r * Math.cos(rad(az)), c[1] + r * Math.sin(rad(az))];

// A closed loop of control points [az, R, hw, h] around centre c as an open spline whose two ends meet at the seam (the first point repeated).
export function loopPoints(c, pts, dr = 0) { const P = pts.map(([az, R, hw, h]) => [...polar(c, az, R + dr), hw, h]); P.push([...P[0]]); return P; }

export function build(prologue, gates, params, masks, opts = {}) {
  const F = [], names = new Set();
  const nm = n => { if (names.has(n)) throw new Error('duplicate feature name ' + n); names.add(n); return n; };
  const plateau = (name, x, y, flat, cliff, top) => F.push({ kind: 'plateau', x_dm: q(x), y_dm: q(y), r_dm: q(flat), cliff_dm: q(cliff), top_cm: q(top), name: nm(name) });
  const channel = (name, pts, wall, spline = false) => { const f = { kind: 'channel', pts: pts.map(([x, y, hw, h]) => [q(x), q(y), q(hw), q(h)]), wall_dm: q(wall), name: nm(name) }; if (spline) f.spline = true; F.push(f); };
  const range = (name, pts, k, spline = true) => { const f = { kind: 'range', rugged_pm: Math.round(k), pts: pts.map(([x, y, hw, h]) => [q(x), q(y), q(hw), q(h)]), name: nm(name) }; if (spline) f.spline = true; F.push(f); };
  const massif = (name, x, y, across, along, axisDeg, h) => F.push({ kind: 'massif', x_dm: q(x), y_dm: q(y), across_dm: q(across), along_dm: q(along), axis_mdeg: Math.round(axisDeg * 1000), h_cm: q(h), name: nm(name) });
  const cone = (name, x, y, reach, h) => F.push({ kind: 'cone', x_dm: q(x), y_dm: q(y), reach_dm: q(reach), h_cm: q(h), name: nm(name) });
  const C = params.crater, K = params.caldera, T = gates.terrain;

  // ---- the caldera (floors, lava fronts, volcano, lake, plug, spillway, falls, notches) -----------------------------------------
  if (K && !opts.only) buildCaldera({ F, plateau, channel, range, massif, cone, K, gates, params });

  // ---- the crater rim -------------------------------------------------------------------------------------------------------------
  const c0 = [0, 0];
  // body loop: wide, rugged. points [az, R, hw, h]; `dip` scales hw and h together at a saddle so the crown keeps its angle while the crest dips
  const scaled = pts => pts.map(([az, R, hw, h, dip]) => [az, R, hw * (dip || 1), h * (dip || 1)]);
  range('Rim body', loopPoints(c0, scaled(C.body.pts)), C.body.k);
  range('Rim crown', loopPoints(c0, scaled(C.crown.pts)), 0);
  for (const [i, m] of C.summits.entries()) {
    const [x, y] = polar(c0, m.az, m.R);
    massif(`Rim summit ${i + 1}`, x, y, m.across, m.along, m.az + 90 + (m.skew || 0), m.h);   // along axis tangent to the crest
  }
  for (const [i, b] of C.ribs.entries()) {
    const [x0, y0] = polar(c0, b.az, b.r0), [x1, y1] = polar(c0, b.az + (b.bend || 0), b.r1);
    range(`Rim rib ${i + 1}`, [[x0, y0, b.hw, b.h0], [x1, y1, b.hw, b.h1]], b.k ?? 300, false);
  }
  for (const [i, g] of (C.gap || []).entries()) {   // the breach's flare beyond the narrows: a channel only lowers ground
    channel(`Breach ${i + 1}`, g.pts, g.wall, true);
  }

  // ---- the prologue (derived) -----------------------------------------------------------------------------------------------
  for (const f of prologue.features) F.push(JSON.parse(JSON.stringify(f)));

  const island = {
    format: 'primigenia.island/1', id: 'caldera', size_dm: 32000, island_radius_dm: 60000, n: 1024, scale_pm: 100,
    erosion: { stream_iters: T.stream_iters, droplets: T.droplets },
    nest: prologue.nest,
    features: F, marks: [...prologue.marks, ...((K && K.marks) || []).map(m => ({ name: m.name, kind: m.kind, x_dm: q(m.x), y_dm: q(m.y) }))],
  };
  if (masks) island.masks = masks;
  return island;
}

function buildCaldera({ F, plateau, channel, range, massif, cone, K, gates, params }) {
  // filled in step 4
  void F; void plateau; void channel; void range; void massif; void cone; void K; void gates; void params;
}

if (process.argv[1] && /caldera_rim\.mjs$/.test(process.argv[1])) {
  const prologue = JSON.parse(fs.readFileSync('data/islands/caldera.prologue.json', 'utf8'));
  const gates = JSON.parse(fs.readFileSync('data/islands/caldera.gates.json', 'utf8'));
  const params = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8'));
  const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
  const masks = o('--masks') ? JSON.parse(fs.readFileSync(o('--masks'), 'utf8')) : null;
  const out = build(prologue, gates, params, masks, { only: o('--only') });
  const path = o('--out') || 'data/islands/caldera.island.json';
  fs.writeFileSync(path, JSON.stringify(out, null, 1) + '\n');
  console.log(`${path}: ${out.features.length} features`);
}
