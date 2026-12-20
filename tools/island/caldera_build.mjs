// ISL-C round 2: derive the crater from greybox, build the two rims (caldera_rim.mjs), make the masks from the ONE terrain's shape, pack, and write
// the derived files:  data/islands/caldera.island.json, godot/game/data/islands/caldera.isl, data/islands/caldera.sectors.json,
// godot/game/data/islands/caldera.terrain.json (the `terrain` block of caldera.gates.json, the copy game_params("caldera") reads).
//   node tools/island/caldera_build.mjs [outdir=build/island/caldera] [--write]
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import { readAll, run } from './caldera_pipe.mjs';
export const sectorsJson = (gates, params) => ({
  _what: 'DERIVED by tools/island/caldera_build.mjs from caldera_params.json and caldera.gates.json. Azimuths are atan2(z - 50, x - 250) in degrees seen from the caldera centre (x east, z south).',
  caldera_centre: params.caldera.centre,
  crater: { centre: [0, 0], gap_az_deg: 0, gap_half_deg: 15 },
  sectors: [...params.caldera.sectors.map(s => ({ name: s.name, kind: s.kind, az_deg: s.az, half_deg: s.half })), { name: 'west', kind: 'hold', az_deg: 180, half_deg: 30 }],
  falls: { x: 1240, z: 320 },
  wall_band_deg: gates.wall_band_deg, hold_deg: gates.hold_deg,
});
if (process.argv[1] && /caldera_build\.mjs$/.test(process.argv[1])) {
  const a = process.argv.slice(2), out = a.find(x => !x.startsWith('--')) || 'build/island/caldera';
  execFileSync('node', ['tools/island/caldera_from_greybox.mjs'], { stdio: 'inherit' });
  const all = readAll(), r = run(all, out);
  console.log('authored-look checks:', JSON.stringify(r.check), ' masks:', JSON.stringify(r.maskStats));
  if (a.includes('--write')) {
    fs.copyFileSync(r.json, 'data/islands/caldera.island.json');
    fs.copyFileSync(r.isl, 'godot/game/data/islands/caldera.isl');
    fs.writeFileSync('data/islands/caldera.sectors.json', JSON.stringify(sectorsJson(all.gates, all.params), null, 1) + '\n');
    fs.writeFileSync('godot/game/data/islands/caldera.terrain.json', JSON.stringify(all.gates.terrain, null, 1) + '\n');
    console.log('wrote data/islands/caldera.island.json, caldera.sectors.json, godot/game/data/islands/caldera.isl, caldera.terrain.json');
  }
}
