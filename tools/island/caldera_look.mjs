// ISL-C step 7: godot/game/data/looks/caldera.look.json = greybox.look.json turned like the island ((x, z) -> (-z, x)), the pass
// polylines cut at the gap mouth (r 285 m; the spillway takes over), plus the caldera's own zones.
//   node tools/island/caldera_look.mjs [--check]
import fs from 'node:fs';
const SRC = 'godot/game/data/looks/greybox.look.json', OUT = 'godot/game/data/looks/caldera.look.json';
const turn = ([x, z]) => [-z, x];
const cutPass = pts => { const out = []; for (const p of pts) { if (Math.hypot(...p) > 290) break; out.push(p); } out.push([285, 0]); return out; };
const g = JSON.parse(fs.readFileSync(SRC, 'utf8'));
const conv = o => {
  const c = JSON.parse(JSON.stringify(o));
  if (c.pts) { const pass = /pass/.test(c.id); c.pts = (pass ? c.pts.filter((_, i, a) => true) : c.pts).map(p => p.slice(0, 2)); if (pass) c.pts = cutPass(c.pts); c.pts = c.pts.map(turn); }
  if (c.x !== undefined && c.z !== undefined) { const [x, z] = turn([c.x, c.z]); c.x = x; c.z = z; }
  return c;
};
const zones = g.zones.map(conv);
zones.push(
  { id: 'caldera_lake_bank', layer: 'bank', shape: 'circle', x: 650, z: 450, r: 60, feather: 30, strength: 0.9 },
  { id: 'caldera_floor_meadow', layer: 'meadow', shape: 'circle', x: 250, z: 50, r: 260, feather: 120, strength: 0.7 },
  { id: 'spillway_floor', layer: 'meadow', shape: 'polyline', pts: [[285, 0], [330, 60], [420, 170], [520, 290], [610, 400]], half_width: 8, inner: 0, feather: 8, strength: 0.8 },
  { id: 'plug_clearing', layer: 'clearing', shape: 'circle', x: 770, z: 5, r: 40, feather: 30, strength: 0.9 },
  { id: 'fumarole_flat', layer: 'clearing', shape: 'circle', x: -350, z: 350, r: 60, feather: 30, strength: 0.9 },
);
const keep = g.keep_out.filter(k => k.id !== 'mark_far_grey_needle').map(conv);
keep.push({ id: 'mark_plug', shape: 'circle', x: 770, z: 5, r: 14 }, { id: 'mark_lake', shape: 'circle', x: 650, z: 450, r: 40 });
const out = {
  _doc: 'Look map of the caldera island (docs/briefs/isl-c.md step 7). Derived by tools/island/caldera_look.mjs from greybox.look.json turned (x, z) -> (-z, x), plus the caldera zones. Same file format as greybox.look.json. Rules the zones cannot express yet (slope is not an input of the look map) are listed in `rules` for the loader port (step 10).',
  version: 1, island: 'caldera', zones, keep_out: keep,
  rules: { forest_max_slope_deg: 40, bare_rock_above_slope_deg: 45, scrub_on_apron: 'sparse', crest_and_outer_flank: 'scrub and grass', boulders_on_apron: 'visual props only (valley_props.gd)' },
};
const text = JSON.stringify(out, null, 1) + '\n';
if (process.argv.includes('--check')) { if (!fs.existsSync(OUT) || fs.readFileSync(OUT, 'utf8') !== text) { console.error(`${OUT} is stale: node tools/island/caldera_look.mjs`); process.exit(1); } console.log(`checked ${OUT}`); }
else { fs.writeFileSync(OUT, text); console.log(`wrote ${OUT} (${zones.length} zones)`); }
