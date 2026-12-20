#!/bin/bash
# ISL-C: derive, rim, masks, pack. tools/island/caldera_build.sh [outdir] [--write]   (default outdir build/island/caldera, nothing in data/ is touched without --write)
# pass 0 shape without lines -> where the wall is -> pass 1 with the climbing lines -> masks from that shape -> final island with masks
set -e
out=${1:-build/island/caldera}; mkdir -p $out
node tools/island/caldera_from_greybox.mjs >/dev/null
CLI="build/terrain_cli dump --seed 1 --base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0"
node tools/island/caldera_rim.mjs --out $out/p0.json >/dev/null
node tools/island/pack.mjs $out/p0.json $out/p0.isl >/dev/null
$CLI --desc $out/p0.isl --out $out/p0.dump >/dev/null
shapes=$out/p0.dump
for sd in 7 42 2 3 5; do build/terrain_cli dump --seed $sd --base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --desc $out/p0.isl --out $out/p0s$sd.dump >/dev/null; shapes=$shapes,$out/p0s$sd.dump; done
node tools/island/caldera_rim.mjs --shape $shapes --out $out/p1.json >/dev/null
node tools/island/pack.mjs $out/p1.json $out/p1.isl >/dev/null
$CLI --desc $out/p1.isl --out $out/p1.dump >/dev/null
mshapes=$out/p1.dump
for sd in 7 42 2 3 5; do build/terrain_cli dump --seed $sd --base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --desc $out/p1.isl --out $out/p1s$sd.dump >/dev/null; mshapes=$mshapes,$out/p1s$sd.dump; done
node tools/island/caldera_masks.mjs $mshapes tools/island/caldera_params.json $out/masks.json $out/p1.json.lines.json
node tools/island/caldera_rim.mjs --shape $shapes --masks $out/masks.json --out $out/final.json >/dev/null
node tools/island/pack.mjs $out/final.json $out/final.isl
if [ "$2" = "--write" ]; then
  cp $out/final.json data/islands/caldera.island.json
  cp $out/final.json.lines.json data/islands/caldera.lines.json
  cp $out/final.isl godot/game/data/islands/caldera.isl
fi
