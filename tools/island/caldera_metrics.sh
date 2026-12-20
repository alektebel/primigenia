#!/bin/bash
# ISL-C: the five wall-likeness numbers and the sight check, greybox ("before") against the caldera ("after"), seeds 1, 7, 42.
# make caldera-metrics   (needs build/terrain_cli; writes docs/evidence/island/isl-c/wallness*.{txt,json} and sight.txt)
set -e
O=docs/evidence/island/isl-c; W=build/island/wn; mkdir -p $O $W
short() { node tools/island/caldera_walls.mjs "$@" | node -e "
const j=JSON.parse(require('fs').readFileSync(0,'utf8'));
console.log('crestH range',j.crest_height_range_m.toFixed(1),'sd',j.crest_height_std_m.toFixed(1),'| crestR sd',j.crest_radius_std_m.toFixed(1),j.crest_radius_min_max_m.join('-'),'| harm>8 h',j.crest_height_harmonics.max_share_above_8,'r',j.crest_radius_harmonics.max_share_above_8,'| elev range',j.crest_elevation_range_deg.toFixed(1),'| zones',j.three_zones_pct.toFixed(0),'% band',j.band_present_pct.toFixed(0),'% riseMin',j.band_rise_min_m.toFixed(1),'meanRise',j.band_rise_mean_m.toFixed(1),'steepestMin',j.steepest_deg_min_over_azimuths.toFixed(1))"; }
: > $O/wallness.txt; : > $O/sight.txt
for sd in 1 7 42; do
  build/terrain_cli dump --desc godot/game/data/islands/greybox.isl --seed $sd --base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --out $W/gb$sd.dump >/dev/null
  build/terrain_cli dump --desc godot/game/data/islands/caldera.isl --seed $sd --stream 0 --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --out $W/cal$sd.dump >/dev/null
  echo "greybox seed $sd: $(short $W/gb$sd.dump --gap-az 270 --hold 55 --r1 300)" >> $O/wallness.txt
  echo "caldera seed $sd (hold 70): $(short $W/cal$sd.dump --hold 70 --r1 270)" >> $O/wallness.txt
  echo "caldera seed $sd (hold 76.1): $(short $W/cal$sd.dump --hold 76.1 --r1 270)" >> $O/wallness.txt
  node tools/island/caldera_walls.mjs $W/gb$sd.dump --gap-az 270 --hold 55 --r1 300 > $O/wallness-greybox-seed$sd.json
  node tools/island/caldera_walls.mjs $W/cal$sd.dump --hold 70 --r1 270 > $O/wallness-caldera-seed$sd.json
  echo "seed $sd $(node tools/island/caldera_sight.mjs $W/cal$sd.dump)" >> $O/sight.txt
done
cat $O/wallness.txt $O/sight.txt
