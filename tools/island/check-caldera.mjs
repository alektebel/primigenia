// ISL-C: island-pack-check for the caldera. The crater is derived from greybox, the rim and masks come from caldera_build.mjs,
// and the packed blob is checked byte for byte. (The rim step needs terrain_cli; `make caldera-build` regenerates all three.)
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
import { packIsland } from './pack.mjs';
execFileSync('node', ['tools/island/caldera_from_greybox.mjs', '--check'], { stdio: 'inherit' });
const src = JSON.parse(fs.readFileSync('data/islands/caldera.island.json', 'utf8'));
const prologue = JSON.parse(fs.readFileSync('data/islands/caldera.prologue.json', 'utf8'));
const crater = prologue.features.map(f => JSON.stringify(f)), have = src.features.map(f => JSON.stringify(f));
for (const [i, f] of crater.entries()) if (!have.includes(f)) { console.error(`caldera.island.json lacks derived feature ${prologue.features[i].name}: make caldera-build`); process.exit(1); }
if (JSON.stringify(src.nest) !== JSON.stringify(prologue.nest)) { console.error('caldera.island.json nest differs from the derived nest: make caldera-build'); process.exit(1); }
const wanted = Buffer.from(packIsland(src)), path = 'godot/game/data/islands/caldera.isl';
if (!fs.existsSync(path) || !fs.readFileSync(path).equals(wanted)) { console.error(`${path} is stale (make island-pack)`); process.exit(1); }
if (src.features.length > 96) { console.error('too many features'); process.exit(1); }
const gates = JSON.parse(fs.readFileSync('data/islands/caldera.gates.json', 'utf8'));
const tcopy = 'godot/game/data/islands/caldera.terrain.json';
if (!fs.existsSync(tcopy) || JSON.stringify(JSON.parse(fs.readFileSync(tcopy, 'utf8'))) !== JSON.stringify(gates.terrain)) { console.error(`${tcopy} differs from the terrain block of caldera.gates.json (A242.4): make caldera-build`); process.exit(1); }
if (src.erosion.droplets !== gates.terrain.droplets || src.erosion.stream_iters !== gates.terrain.stream_iters) { console.error('caldera.island.json erosion block differs from the terrain block of caldera.gates.json: make caldera-build'); process.exit(1); }
if (!fs.existsSync('data/islands/caldera.sectors.json')) { console.error('data/islands/caldera.sectors.json is missing: make caldera-build'); process.exit(1); }
console.log(`checked ${path} (${wanted.length} bytes, ${src.features.length} features, ${src.marks.length} marks)`);
