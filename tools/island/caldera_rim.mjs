// ISL-C steps 4 to 6: the crater rim, the caldera around it, the climbing lines. Writes data/islands/caldera.island.json
// from caldera.prologue.json (step 3) and caldera.gates.json. Every number is a starting value (docs/briefs/isl-c.md); the
// "calibration" comments say what was measured. Units: positions and lengths in metres here; the island file stores them
// as scale_pm 100 design decimetres (1 unit = 1 cm of world), heights in cm, as greybox does.
//   node tools/island/caldera_rim.mjs [--masks file.json]    (masks are made by tools/island/caldera_masks.mjs from the shape)
import fs from 'node:fs';
import { loadDump } from './terrain_dump.mjs';
const path0 = argv => { const o = argv.indexOf('--out'); return o > 0 ? argv[o + 1] : 'data/islands/caldera.island.json'; };
const M = 100;                                              // metres -> file units (plateau, cone, channel, range, marks)
const q = v => Math.round(v * M);
const rad = d => d * Math.PI / 180;

export function build(prologue, gates, masks, shape) {
  const F = [];
  const plateau = (name, x, y, flat, cliff, top) => F.push({ kind: 'plateau', x_dm: q(x), y_dm: q(y), r_dm: q(flat), cliff_dm: q(cliff), top_cm: q(top), name });
  const channel = (name, pts, wall) => F.push({ kind: 'channel', pts: pts.map(([x, y, hw, h]) => [q(x), q(y), q(hw), q(h)]), wall_dm: q(wall), name });

  // ---- the caldera (step 5): a window 3.2 km square, centre of the crater at (0, 0), the caldera around (250, 50) -------------
  // Plateaus apply in order, so what comes later cuts into what comes earlier: uplands, crest bumps, then the scallops
  // (ledge L, floor D), the lake, the plug; then the crater rim; then the prologue.
  const K = gates._caldera;
  for (const u of K.uplands) plateau(u.name, u.x, u.y, u.flat, u.cliff, u.top);
  for (const [i, s] of K.scallops.entries()) plateau(`Ledge ${i + 1}`, s.x, s.y, s.R + K.band_w + K.ledge_gap, K.cliff_w, K.ledge_top);
  for (const [i, s] of K.scallops.entries()) plateau(`Collapse ${i + 1}`, s.x, s.y, s.R, K.band_w, s.floor);
  plateau('Lake hollow', K.lake.x, K.lake.y, K.lake.flat, K.lake.cliff, K.lake.top);
  plateau('Plug', K.plug.x, K.plug.y, K.plug.flat, K.plug.cliff, K.plug.top);
  for (const [i, p] of (K.extra || []).entries()) plateau(p.name, p.x, p.y, p.flat, p.cliff, p.top);

  // ---- the crater rim (step 4): shelves, bumps, bands, slumps, saddles, apron ------------------------------------------------
  const C = gates._crater, at = (r, th) => [r * Math.cos(rad(th)), r * Math.sin(rad(th))];
  // per lobe i (centre c_i, crest radius R from it, crest height crest_i): shelf (crest), shoulder S (top crest - shoulder_drop),
  // band B (top band_top). Later lobes win where shelves overlap, so the crest height changes smoothly along the ring.
  const geom = l => { const shelf = l.R - C.lip, sh = shelf - C.shoulder_w - C.m1, band = sh - C.band_w - C.m2; return { shelf, sh, band }; };
  for (const [i, l] of C.lobes.entries()) { const [cx, cy] = at(l.d, l.theta); plateau(`Rim shelf ${i + 1}`, cx, cy, geom(l).shelf, C.flank_w, l.crest); }
  for (const [i, l] of C.lobes.entries()) { const [cx, cy] = at(l.d, l.theta); plateau(`Rim shoulder ${i + 1}`, cx, cy, geom(l).sh, C.shoulder_w, l.crest - C.shoulder_drop); }
  for (const [i, l] of C.lobes.entries()) { const [cx, cy] = at(l.d, l.theta); plateau(`Rim band ${i + 1}`, cx, cy, geom(l).band, C.band_w, C.band_top); }
  for (const [i, s] of C.slumps.entries()) { const [x, y] = at(s.r, s.theta); plateau(`Slump ${i + 1}`, x, y, s.flat, C.band_w, C.band_top); }
  // false breaks: a channel only lowers ground above its floor, so the notch cuts the crest and leaves the band below it
  for (const [i, s] of C.saddles.entries()) { const [x0, y0] = at(s.r0, s.theta), [x1, y1] = at(s.r1, s.theta); channel(`Crest saddle ${i + 1}`, [[x0, y0, s.hw, s.floor], [x1, y1, s.hw, s.floor]], s.wall); }
  plateau('Rim apron', 0, 0, 175, C.apron_w, 105);

  // ---- drainage, falls slot, notches, lines (channels cut only where the ground is higher than their floor) -----------------
  const ch = K.channels;
  channel('Spillway', ch.spillway.map(([x, y, hw, h]) => [x, y, hw, h]), ch.spillway_wall);
  const fw = gates.falls_slot_width_m / 2;
  channel('Falls slot', ch.falls.map(([x, y, h]) => [x, y, fw, h]), ch.falls_wall);
  for (const [i, n] of ch.notches.entries()) channel(`Notch ${i + 1}`, n.pts.map(([x, y]) => [x, y, n.hw, n.floor]), n.wall);
  // the climbing lines: a 56 degree gorge floor from the crest down to the foot, then flat out across the wall's skirt
  const lines = [];
  // `shape` is a list of shape dumps of the same island (no lines) at different seeds: the route must be cut in every seed.
  if (shape && shape.length) for (const L of K.lines) {
    const dir = [Math.cos(rad(L.az)), Math.sin(rad(L.az))], c0 = K.centre;
    const at = r => [c0[0] + dir[0] * r, c0[1] + dir[1] * r];
    const gAt = (T, r) => { const [x, y] = at(r); return T.ground(x, y); };
    const gmin = r => Math.min(...shape.map(T => gAt(T, r)));          // the lowest ground over the seeds at this distance
    // crest of the upland on this ray (seed 1 decides where the line ends: first point within 3 m of the maximum)
    let best = -1e9; for (let r = 300; r < 1450; r += 2) best = Math.max(best, gAt(shape[0], r));
    let r1 = 300; while (gAt(shape[0], r1) < best - 3) r1 += 2;
    let r2 = r1; while (r2 > 100 && Math.max(...shape.map(T => gAt(T, r2))) > K.floor_ref + 8) r2 -= 2;   // the foot: the floor, in every seed
    const hg = gmin(r2) + 1, hc = gAt(shape[0], r1);
    // the route's floor: the suffix minimum of the lowest ground (so it never rises into a seed's dip and then drops), then limited to L.deg
    // going up from the foot. A channel only lowers ground, so the floor is always at or below the ground in every seed and the route is cut
    // wherever a seed's ground is higher: a tier is crossed flat, the faces above and below it are ramped.
    const grade = Math.tan(rad(L.deg)), ds = 3, rs = [];
    for (let r = r2; r < r1 + 300; r += ds) rs.push(r);
    // i1: 36 m past the seed-1 crest, because the cliff edge moves by 15 m or more between seeds
    const g0 = rs.map(gmin), i1 = rs.findIndex(r => r >= r1 + 36), top = Math.min(...g0.slice(Math.max(0, i1 - 2), i1 + 3));
    const suf = g0.map((g, i) => i <= i1 ? g : top);                 // beyond the crest the ground falls to the outside: the route only has to reach the top
    for (let i = i1 - 1; i >= 0; i--) suf[i] = Math.min(suf[i], suf[i + 1]);
    const pts = [[...at(r2 - L.tail), L.hw, hg]]; let f = hg, cut = 0, done = -1;
    for (let i = 0; i < rs.length; i++) {
      f = done < 0 ? Math.min(suf[i], f + ds * grade) : f + ds * grade; if (g0[i] - f > 0.4) cut++;
      if (i % 2 === 0) pts.push([...at(rs[i]), L.hw, f]);
      // the evaluator adds 1.5 x its "hills" noise (a few metres, smooth) to every channel floor, so the cut ends 5 to 8 m short of where
      // f meets the top: keep climbing 18 m past it, above the ground, so the cut closes by itself and no step is left at the lip
      if (done < 0 && i > i1 && suf[i] - f < 0.3) done = i;
      if (done >= 0 && i >= done + 6) break;
    }
    channel(`Climbing line ${L.name}`, pts, L.wall);
    const pc = at(r1), pf = at(r2);
    lines.push({ name: L.name, az: L.az, crest: pc, foot: pf, deg: L.deg, crest_h: hc, foot_h: hg, points: pts.length, cut_samples: cut, hw: L.hw, route: pts.map(([x, y, , h]) => [+x.toFixed(2), +y.toFixed(2), +h.toFixed(2)]) });
  }

  // ---- the prologue (derived) -----------------------------------------------------------------------------------------------
  for (const f of prologue.features) F.push(JSON.parse(JSON.stringify(f)));

  const island = {
    format: 'primigenia.island/1', id: 'caldera', size_dm: 32000, island_radius_dm: 60000, n: 1024, scale_pm: 100,
    erosion: gates._erosion,
    nest: prologue.nest,
    features: F, marks: [...prologue.marks, ...K.marks.map(m => ({ name: m.name, kind: m.kind, x_dm: q(m.x), y_dm: q(m.y) }))],
  };
  if (masks) island.masks = masks;
  island._lines = lines;
  return island;
}
if (process.argv[1] && /caldera_rim\.mjs$/.test(process.argv[1])) {
  const prologue = JSON.parse(fs.readFileSync('data/islands/caldera.prologue.json', 'utf8'));
  const gates = JSON.parse(fs.readFileSync('data/islands/caldera.gates.json', 'utf8'));
  const params = JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8'));
  gates._crater = params.crater; gates._erosion = params.erosion; gates._caldera = params.caldera;
  const mi = process.argv.indexOf('--masks');
  const masks = mi > 0 ? JSON.parse(fs.readFileSync(process.argv[mi + 1], 'utf8')) : null;
  const si = process.argv.indexOf('--shape');
  let shape = null; if (si > 0) shape = process.argv[si + 1].split(',').map(loadDump);
  const out = build(prologue, gates, masks, shape);
  const lines = out._lines; delete out._lines;
  if (lines && lines.length) fs.writeFileSync(path0(process.argv) + '.lines.json', JSON.stringify(lines, null, 1));
  const o = process.argv.indexOf('--out');
  const path = o > 0 ? process.argv[o + 1] : 'data/islands/caldera.island.json';
  fs.writeFileSync(path, JSON.stringify(out, null, 1) + '\n');
  console.log(`${path}: ${out.features.length} features`);
}
