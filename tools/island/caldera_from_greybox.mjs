// ISL-C step 3: the prologue part of the caldera island, derived from greybox (docs/briefs/isl-c.md).
//   node tools/island/caldera_from_greybox.mjs [--check]
// Reads data/islands/greybox.island.json, writes data/islands/caldera.prologue.json: the crater floor, hollows, channels,
// ledge, goat path, sinkhole approach, nest, pond and marks, turned 90 degrees (x, y) -> (-y, x) so the pass faces east
// and lifted LIFT_CM. Nothing of the valley cliff ring, the crest shelf, the 40 buttresses or the far needle is copied.
// scale_pm stays 100 as greybox, so every number is an exact copy (no rounding). `--check` fails when the file is stale
// (make island-pack-check), which is what keeps fixes made to greybox during the alpha flowing into the crater.
import fs from 'node:fs';
export const LIFT_CM = 6000;                       // greybox floor 32 m -> crater floor about 92 m (home hollow 100 m)
export const DROP = new Set(['Valley cliff ring', 'Cliff crest shelf', 'Far grey needle']);   // plus every 'Cliff buttress NN'
const turn = (x, y) => [-y, x];
export function derive(grey) {
  const feats = [];
  for (const f of grey.features) {
    if (DROP.has(f.name) || /^Cliff buttress/.test(f.name)) continue;
    const g = JSON.parse(JSON.stringify(f));
    if (f.kind === 'plateau' || f.kind === 'cone') { [g.x_dm, g.y_dm] = turn(f.x_dm, f.y_dm); }
    if (f.kind === 'plateau') g.top_cm = f.top_cm + LIFT_CM;
    if (f.pts) g.pts = f.pts.map(([x, y, hw, h]) => { const [a, b] = turn(x, y); return [a, b, hw, f.kind === 'channel' ? h + LIFT_CM : h]; });
    // a range's heights are heights above the ground, which has been lifted already: unchanged
    feats.push(g);
  }
  const marks = grey.marks.filter(m => m.name !== 'Far grey needle').map(m => { const [x, y] = turn(m.x_dm, m.y_dm); return { ...m, x_dm: x, y_dm: y }; });
  const lake = grey.nest.lake, [lx, ly] = turn(lake.x_dm, lake.y_dm);
  return {
    _what: 'DERIVED from data/islands/greybox.island.json by tools/island/caldera_from_greybox.mjs. Do not edit; edit greybox or the tool.',
    lift_cm: LIFT_CM, turn: '(x, y) -> (-y, x)',
    nest: { r_dm: grey.nest.r_dm, floor_cm: grey.nest.floor_cm + LIFT_CM, lake: { ...lake, x_dm: lx, y_dm: ly } },
    features: feats, marks,
  };
}
if (process.argv[1] && /caldera_from_greybox\.mjs$/.test(process.argv[1])) {
  const grey = JSON.parse(fs.readFileSync('data/islands/greybox.island.json', 'utf8'));
  const out = JSON.stringify(derive(grey), null, 1) + '\n', path = 'data/islands/caldera.prologue.json';
  if (process.argv.includes('--check')) {
    if (!fs.existsSync(path) || fs.readFileSync(path, 'utf8') !== out) { console.error(`${path} is stale against greybox (make caldera-build)`); process.exit(1); }
    console.log(`checked ${path}`);
  } else { fs.writeFileSync(path, out); console.log(`${path}: ${derive(grey).features.length} features, ${derive(grey).marks.length} marks`); }
}
