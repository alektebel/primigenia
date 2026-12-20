cd /home/diego/Desarrollo/cpore-wt/isl-c
O="node tools/island/orbit_render.mjs --orbit --frames 120 --fps 24 --size 960x540"
V=build/isl-c2/videos
$O --dump build/isl-c2/r2.dump --radius 650 --eye 480 --target 0,100,0 --out $V/crater-r2.mp4 --scratch build/isl-c2/fr/cr2
$O --dump build/isl-c2/r1-s1.dump --radius 650 --eye 480 --target 0,100,0 --out $V/crater-r1.mp4 --scratch build/isl-c2/fr/cr1
$O --dump build/isl-c2/grey-s1.dump --rotate -90 --radius 650 --eye 480 --target 0,100,0 --out $V/crater-grey.mp4 --scratch build/isl-c2/fr/cg
$O --dump build/isl-c2/r2.dump --radius 1500 --eye 900 --target 250,100,50 --fov 60 --out $V/caldera-r2.mp4 --scratch build/isl-c2/fr/kr2
$O --dump build/isl-c2/r1-s1.dump --radius 1500 --eye 900 --target 250,100,50 --fov 60 --out $V/caldera-r1.mp4 --scratch build/isl-c2/fr/kr1
$O --dump build/isl-c2/r2.dump --palette gate --band 54,57 --hold 72 --radius 1500 --eye 900 --target 250,100,50 --fov 60 --out $V/caldera-r2-gate.mp4 --scratch build/isl-c2/fr/kg
node tools/island/orbit_render.mjs --sbs $V/crater-r1.mp4 $V/crater-r2.mp4 $V/crater-r1-r2.mp4 --labels "round 1,round 2"
node tools/island/orbit_render.mjs --sbs $V/caldera-r1.mp4 $V/caldera-r2.mp4 $V/caldera-r1-r2.mp4 --labels "round 1,round 2"
echo ALLDONE
