#!/bin/bash
# ISL-C3: the orbit videos at the full 240 frames (CPU height-field renderer, 960x540, 24 fps). Dumps: build/isl-c3/r3.dump (final terrain), build/isl-c2/{r2,r1-s1,grey-s1}.dump.
cd "$(dirname "$0")/../.." || exit 2
O="node tools/island/orbit_render.mjs --orbit --frames 240 --fps 24 --size 960x540 --workers 3"
V=build/isl-c3/videos; F=build/isl-c3/fr; mkdir -p $V $F
C="--radius 650 --eye 480 --target 0,100,0"; K="--radius 1500 --eye 900 --target 250,100,50 --fov 60"
nice -n 10 $O --dump build/isl-c3/r3.dump $C --out $V/crater-r3.mp4 --scratch $F/cr3
nice -n 10 $O --dump build/isl-c3/r3.dump $K --out $V/caldera-r3.mp4 --scratch $F/kr3
nice -n 10 $O --dump build/isl-c3/r3.dump --palette gate --band 53.4,54.4 --hold 72 $K --out $V/caldera-r3-gate.mp4 --scratch $F/kg3
nice -n 10 $O --dump build/isl-c2/r2.dump $C --out $V/crater-r2.mp4 --scratch $F/cr2
nice -n 10 $O --dump build/isl-c2/r2.dump $K --out $V/caldera-r2.mp4 --scratch $F/kr2
nice -n 10 $O --dump build/isl-c2/r1-s1.dump $C --out $V/crater-r1.mp4 --scratch $F/cr1
nice -n 10 $O --dump build/isl-c2/grey-s1.dump --rotate -90 $C --out $V/crater-grey.mp4 --scratch $F/cg
nice -n 10 node tools/island/orbit_render.mjs --sbs $V/crater-r2.mp4 $V/crater-r3.mp4 $V/crater-r2-r3.mp4 --labels "round 2,round 3"
nice -n 10 node tools/island/orbit_render.mjs --sbs $V/caldera-r2.mp4 $V/caldera-r3.mp4 $V/caldera-r2-r3.mp4 --labels "round 2,round 3"
echo ALLDONE
