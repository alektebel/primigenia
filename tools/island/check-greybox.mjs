// FL1: check the derived blob without writing it (same packer as Star massif).
import fs from 'node:fs';
import { packIsland } from './pack.mjs';
const source = JSON.parse(fs.readFileSync('data/islands/greybox.island.json', 'utf8'));
// FL6a starting geometry (brief §1); generated-grid checks live in test_first_loop_valley.gd.
import assert from 'node:assert/strict';
const scale = source.scale_pm / 1000;
const feature = name => {
  const f = source.features.find(f => f.name === name);
  assert.ok(f, `missing FL6a feature: ${name}`);
  return f;
};
const ring = feature('Valley cliff ring');
assert.equal(ring.kind, 'ring');
assert.equal(ring.r_dm, 2100);
assert.equal(ring.half_dm, 300);
assert.equal(ring.h_cm, 4000);
const pass = feature('Only northern pass');
assert.equal(pass.kind, 'channel');
assert.equal(pass.pts[0][2] * scale, 60);
assert.ok(pass.pts.slice(1, 5).every(p => p[2] * scale === 60),
  '12m grid-safe slot (starting value tuned from 8m)');
assert.equal(pass.pts[4][2] * scale, 60);
assert.ok(Math.abs(pass.pts.at(-1)[1] - pass.pts[0][1]) * scale >= 600, 'pass spans ring');
const ledge = feature('Pass ledge');
assert.equal(ledge.kind, 'plateau');
assert.equal(ledge.r_dm * scale, 60);
const goat = feature('Goat path');
assert.equal(goat.kind, 'range');
let length = 0;
for (let i = 1; i < goat.pts.length; ++i) {
  const a = goat.pts[i - 1], b = goat.pts[i];
  const distance = Math.hypot(b[0] - a[0], b[1] - a[1]) / 10 * scale;
  length += distance;
  assert.ok(a[3] >= b[3], 'path descends from ledge');
  assert.ok((a[3] - b[3]) / 100 / distance <= 0.35, 'path authored grade <= .35');
}
assert.ok(length >= 45 && length <= 65, `goat path length ${length}`);
for (const name of ['Pass guard', 'Pass out', 'Ledge lip', 'Sinkhole'])
  assert.ok(source.marks.some(m => m.name === name), `missing ${name} mark`);
const mark = name => source.marks.find(m => m.name === name);
const guard = mark('Pass guard'), sink = mark('Sinkhole');
assert.ok((sink.y_dm - guard.y_dm) * scale >= 200 && (sink.y_dm - guard.y_dm) * scale <= 300);
assert.ok(Math.abs(sink.x_dm - guard.x_dm) * scale >= 60 && Math.abs(sink.x_dm - guard.x_dm) * scale <= 100);
const wanted = Buffer.from(packIsland(source));
const path = 'godot/game/data/islands/greybox.isl';
if (!fs.existsSync(path) || !fs.readFileSync(path).equals(wanted)) {
  console.error(`${path} is stale (make island-pack)`);
  process.exit(1);
}
console.log(`checked ${path} (${wanted.length} bytes)`);
