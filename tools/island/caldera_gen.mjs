// ISL-C round 2 (A242.4): ONE terrain. The generation parameters of the caldera island live in the `terrain` block of
// data/islands/caldera.gates.json and nowhere else; every tool builds its terrain_cli call from here.
//   import { terrainBlock, cliArgs, dump } from './caldera_gen.mjs'
//   node tools/island/caldera_gen.mjs file.isl out.dump [--seed N] [--base]     (seed defaults to terrain.seed; --seed is the fragility check only)
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
export const gatesPath = 'data/islands/caldera.gates.json';
export function terrainBlock(path = gatesPath) { return JSON.parse(fs.readFileSync(path, 'utf8')).terrain; }
export function cliArgs(t = terrainBlock(), { seed = t.seed, base = false } = {}) {
  const a = ['--seed', String(seed), '--n', '1024', '--warp', String(t.warp_m), '--rivers', '0', '--caves', '0', '--sea-cliffs', '0', '--stream', String(t.stream_iters)];
  if (base) a.push('--base'); else a.push('--thermal', String(t.thermal_iters), '--talus', String(t.talus_deg));   // the island blob carries `droplets` itself (cp_island_apply)
  return a;
}
export function dump(isl, out, opts = {}) {
  execFileSync('build/terrain_cli', ['dump', ...cliArgs(opts.block, opts), '--desc', isl, '--out', out], { stdio: ['ignore', 'pipe', 'inherit'] });
  return out;
}
if (process.argv[1] && /caldera_gen\.mjs$/.test(process.argv[1])) {
  const a = process.argv.slice(2), o = k => { const i = a.indexOf(k); return i >= 0 ? a[i + 1] : undefined; };
  dump(a[0], a[1], { seed: o('--seed') !== undefined ? Number(o('--seed')) : undefined, base: a.includes('--base') });
}
