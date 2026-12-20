// ISL-C round 2: one call from parameters to the finished terrain.  build (no masks) -> pack -> shape dump (--base, the game's warp) -> masks -> build -> pack -> full dump.
//   import { run } from './caldera_pipe.mjs';  const r = run(params, 'build/island/caldera', { only: undefined });
// The generation parameters come from caldera.gates.json `terrain` (caldera_gen.mjs); nothing here types them.
import fs from 'node:fs';
import { build } from './caldera_rim.mjs';
import { packIsland } from './pack.mjs';
import { loadDump } from './terrain_dump.mjs';
import { makeMasks } from './caldera_masks.mjs';
import { dump } from './caldera_gen.mjs';
export const readAll = () => ({
  prologue: JSON.parse(fs.readFileSync('data/islands/caldera.prologue.json', 'utf8')),
  gates: JSON.parse(fs.readFileSync('data/islands/caldera.gates.json', 'utf8')),
  params: JSON.parse(fs.readFileSync('tools/island/caldera_params.json', 'utf8')),
});
export function run({ prologue, gates, params }, outDir, opts = {}) {
  fs.mkdirSync(outDir, { recursive: true });
  const p0 = build(prologue, gates, params, null, opts), f = n => `${outDir}/${n}`;
  fs.writeFileSync(f('p0.isl'), packIsland(p0));
  dump(f('p0.isl'), f('shape.dump'), { block: gates.terrain, base: true });
  const shape = loadDump(f('shape.dump'));
  const polar = (c, az, r) => [c[0] + r * Math.cos(az * Math.PI / 180), c[1] + r * Math.sin(az * Math.PI / 180)];
  const crown_lines = [params.crater.crown.pts.map(([az, R]) => polar([0, 0], az, R))];
  if (params.caldera && !opts.only) crown_lines.push(params.caldera.crown.pts.map(([az, R]) => polar(params.caldera.centre, az, R)));
  const falls_line = params.caldera ? params.caldera.channels.falls.map(([x, y]) => [x, y]) : [[0, 0], [0, 1]];
  const { masks, stats } = makeMasks(shape, { ...params.masks, crown_lines, falls_line, caldera_centre: params.caldera?.centre ?? [250, 50], caldera_radii: params.caldera?.radii ?? [1000, 900] });
  const island = build(prologue, gates, params, masks, opts), check = island._check; delete island._check;
  fs.writeFileSync(f('final.json'), JSON.stringify(island, null, 1) + '\n');
  fs.writeFileSync(f('final.isl'), packIsland(island));
  if (!opts.noFull) dump(f('final.isl'), f('final.dump'), { block: gates.terrain });
  return { check, island, isl: f('final.isl'), json: f('final.json'), shape: f('shape.dump'), full: f('final.dump'), maskStats: stats };
}
if (process.argv[1] && /caldera_pipe\.mjs$/.test(process.argv[1])) {
  const a = process.argv.slice(2), out = a[0] || 'build/island/caldera', r = run(readAll(), out, { only: a.includes('--only-crater') ? 'crater' : undefined });
  console.log(`${r.island.features.length} features; masks ${JSON.stringify(r.maskStats)}; ${r.full}`);
}
