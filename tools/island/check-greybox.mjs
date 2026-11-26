// FL1: check the derived blob without writing it (same packer as Star massif).
import fs from 'node:fs';
import { packIsland } from './pack.mjs';
const source = JSON.parse(fs.readFileSync('data/islands/greybox.island.json', 'utf8'));
const wanted = Buffer.from(packIsland(source));
const path = 'godot/game/data/islands/greybox.isl';
if (!fs.existsSync(path) || !fs.readFileSync(path).equals(wanted)) {
  console.error(`${path} is stale (make island-pack)`);
  process.exit(1);
}
console.log(`checked ${path} (${wanted.length} bytes)`);
