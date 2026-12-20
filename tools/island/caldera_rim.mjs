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
  for (const [i, m] of (C.buttress || []).entries()) {   // round 3: broad masses right behind the crown
    const [x, y] = polar(c0, m.az, m.R);
    massif(`Rim buttress ${i + 1}`, x, y, m.across, m.along, m.az + 90 + (m.skew || 0), m.h);
  }
  for (const [i, m] of (C.crags || []).entries()) {   // round 3: smooth cones on the crown (no spur noise): crags of unequal size at unequal spacing
    const [x, y] = polar(c0, m.az, m.R);
    cone(`Rim crag ${i + 1}`, x, y, m.reach, m.h);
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
  island._check = checkAuthored(island, params);
  return island;
}

function buildCaldera({ F, plateau, channel, range, massif, cone, K, gates }) {
  const c = K.centre, P = (az, r) => polar(c, az, r);
  // floors first: a plateau sets the ground inside its flat radius and suppresses every range inside flat + 2 cliffs (checkAuthored verifies the
  // suppression disc stays >= 60 m from the crown loops and the summits)
  for (const f of K.floors) plateau(f.name, f.x, f.y, f.R, f.cliff, f.top);
  for (const [i, l] of K.lake.entries()) plateau(`Lake hollow ${i + 1}`, l.x, l.y, l.flat, l.cliff, l.top);
  cone('Young volcano', K.volcano.x, K.volcano.y, K.volcano.reach, K.volcano.h);
  massif('Volcano foothills', K.foothills.x, K.foothills.y, K.foothills.across, K.foothills.along, K.foothills.axis, K.foothills.h);
  // the crest: a wide body loop and a narrow tall crown loop on it; open splines whose seam (the repeated first point) is in the west, under the volcano
  range('Caldera body', loopPoints(c, K.body.pts), K.body.k);
  range('Caldera crown', loopPoints(c, K.crown.pts), 0);
  for (const [i, m] of K.summits.entries()) { const [x, y] = P(m.az, m.R); massif(`Caldera summit ${i + 1}`, x, y, m.across, m.along, m.az + 90 + (m.skew || 0), m.h); }
  for (const [i, b] of K.ribs.entries()) {
    const [x0, y0] = P(b.az, b.r0), [x1, y1] = P(b.az + (b.bend || 0), b.r1);
    range(`Caldera rib ${i + 1}`, [[x0, y0, b.hw, b.h0], [x1, y1, b.hw, b.h1]], b.k ?? 300, false);
  }
  massif('Plug', K.plug.x, K.plug.y, K.plug.across, K.plug.along, K.plug.axis, K.plug.h);
  const ch = K.channels, fw = gates.falls_slot_width_m / 2;
  channel('Spillway', ch.spillway, ch.spillway_wall, true);
  channel('Falls slot', ch.falls.map(([x, y, h]) => [x, y, fw, h]), ch.falls_wall, true);
}
export function checkAuthored(island, params) {   // step 7: each failure throws
  const bad = [], F = island.features;
  if (F.length > 96) bad.push(`features ${F.length} > 96`);
  const pts = F.reduce((s, f) => s + (f.pts ? f.pts.length : 0), 0); if (pts > 1024) bad.push(`polyline points ${pts} > 1024`);
  const ev = F.reduce((s, f) => s + (f.pts ? (f.pts.length - 1) * (f.spline ? 16 : 1) : 1), 0); if (ev > 4096) bad.push(`evaluator entries ${ev} > 4096`);
  if (island.marks.length > 32) bad.push(`marks ${island.marks.length} > 32`);
  const prologueNames = new Set(['Gentle first ring', 'Home hollow', 'Grazer hollow', 'Raider hollow', 'Pass ledge']);
  for (const f of F) if (f.kind === 'plateau' && /^(Rim|Crest|Caldera (rim|crest|upland)|Ledge|Shoulder)/i.test(f.name) && !prologueNames.has(f.name)) bad.push(`plateau used as a rim landform: ${f.name}`);
  // channels: no straight run longer than 60 m outside the narrows (spline channels are exempt: they bend)
  for (const f of F) if (f.kind === 'channel' && !f.spline && !/pass|approach|Sinkhole/i.test(f.name)) {
    for (let i = 0; i + 1 < f.pts.length; i++) { const d = Math.hypot(f.pts[i + 1][0] - f.pts[i][0], f.pts[i + 1][1] - f.pts[i][1]) / M; if (d > 60) bad.push(`straight channel ${f.name} segment ${d.toFixed(0)} m`); }
  }
  // no two features of one kind at a constant offset or radius: massifs and ribs must not share across/along/h
  for (const kind of ['massif', 'plateau']) {
    const seen = new Map();
    for (const f of F.filter(x => x.kind === kind && !prologueNames.has(x.name))) { const k = kind === 'massif' ? `${f.across_dm}/${f.along_dm}/${f.h_cm}` : `${f.r_dm}/${f.cliff_dm}/${f.top_cm}`; if (seen.has(k)) bad.push(`${kind} ${f.name} repeats the numbers of ${seen.get(k)}`); seen.set(k, f.name); }
  }
  // round 3: a floor plateau flattens every range inside its flat radius and thins them out to flat + 2 cliffs; the crown and the summits must stay >= 50 m outside that reach
  // (round 2 left the SE floor 63 m from the crown: its crest was flattened and the starter walked out there)
  if (params.caldera) {
    const K = params.caldera, c = K.centre, pol = (az, r) => [c[0] + r * Math.cos(rad(az)), c[1] + r * Math.sin(rad(az))], dense = [];
    for (let i = 0; i + 1 < K.crown.pts.length; i++) { const a = K.crown.pts[i], b = K.crown.pts[i + 1]; for (let t = 0; t < 1; t += .1) dense.push(pol(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)); }
    for (const m of K.summits) dense.push(pol(m.az, m.R));
    for (const f of [...K.floors, ...K.lake.map((l, i) => ({ name: `Lake hollow ${i + 1}`, x: l.x, y: l.y, R: l.flat, cliff: l.cliff }))]) {
      const reach = f.R + 2 * f.cliff, d = Math.min(...dense.map(([x, y]) => Math.hypot(x - f.x, y - f.y)));
      if (d - reach < 50) bad.push(`${f.name}: suppression reach ${reach.toFixed(0)} m is within ${(d - reach).toFixed(0)} m of the crown or a summit (need >= 50)`);
    }
  }
  if (bad.length) throw new Error('authored-look check failed:\n  ' + bad.join('\n  '));
  return { features: F.length, polyline_points: pts, evaluator_entries: ev, marks: island.marks.length };
}
if (process.argv[1] && /caldera_rim\.mjs$/.test(process.argv[1])) {
  const prologue = JSON.parse(fs.readFileSync('data/islands/caldera.prologue.json', 'utf8'));
  const gates = JSON.parse(fs.readFileSync('data/islands/caldera.gates.json', 'utf8'));
  const params = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8'));
  const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
  const masks = o('--masks') ? JSON.parse(fs.readFileSync(o('--masks'), 'utf8')) : null;
  const out = build(prologue, gates, params, masks, { only: o('--only') });
  console.log('authored-look checks ok:', JSON.stringify(out._check)); delete out._check;
  const path = o('--out') || 'data/islands/caldera.island.json';
  fs.writeFileSync(path, JSON.stringify(out, null, 1) + '\n');
  console.log(`${path}: ${out.features.length} features`);
}
