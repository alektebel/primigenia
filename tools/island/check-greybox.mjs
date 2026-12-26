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
// The valley is closed by a mountain ring, not a cliff ring (A257): the crest line goes all the way round, 60 m or more over the floor.
const wall = feature('Valley mountains');
assert.equal(wall.kind, 'range');
assert.ok(wall.over, 'the walls stand on the floor plateau');
assert.ok(wall.pts.every(p => p[3] >= 6000), 'crest at least 60 m over the floor');
const pass = feature('Only northern pass');
assert.equal(pass.kind, 'channel');
assert.ok(pass.pts.slice(0, 5).every(p => p[2] * scale === 70),
  '14m slot: the seed noise shifts it by up to 3m and the way out must stay straight (was 12m between cliffs)');
const stream = feature('Stream');
assert.ok(stream.river, 'the stream carries water');
assert.ok(stream.pts.every((p, k) => !k || p[3] <= stream.pts[k - 1][3]), 'the stream bed never climbs');
const ledge = feature('Pass ledge');
assert.equal(ledge.kind, 'plateau');
assert.equal(ledge.r_dm * scale, 60);
const goat = feature('Goat path');
assert.equal(goat.kind, 'channel');
let length = 0;
for (let i = 1; i < goat.pts.length; ++i) {
  const a = goat.pts[i - 1], b = goat.pts[i];
  const distance = Math.hypot(b[0] - a[0], b[1] - a[1]) / 10 * scale;
  length += distance;
  assert.ok(a[3] >= b[3], 'path descends from ledge');
  assert.ok((a[3] - b[3]) / 100 / distance <= 0.35, 'path authored grade <= .35');
}
assert.ok(length >= 45 && length <= 65, `goat path length ${length}`);
for (const name of ['Grazer hollow', 'Raider hollow', 'Zanco meadow', 'Garfio den', 'Overlook', 'Waterfall', 'Pass guard', 'Pass out', 'Ledge lip', 'Sinkhole'])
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
