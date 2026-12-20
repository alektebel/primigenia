#!/bin/bash
# build the caldera island to build/island/<tag>.{json,isl,dump}: tools/island/caldera_try.sh tag [seed] [base|game]
# base = the shape only; game = the game's pipeline (thermal 8, stream and droplets as the island's block says, warp, rivers, caves, sea cliffs off)
set -e
tag=$1; seed=${2:-1}; mode=${3:-base}
node tools/island/caldera_rim.mjs --out build/island/$tag.nomask.json >/dev/null
node tools/island/pack.mjs build/island/$tag.nomask.json build/island/$tag.nomask.isl >/dev/null
build/terrain_cli dump --desc build/island/$tag.nomask.isl --seed 1 --base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --out build/island/$tag.shape.dump >/dev/null
node tools/island/caldera_masks.mjs build/island/$tag.shape.dump tools/island/caldera_params.json build/island/$tag.masks.json
node tools/island/caldera_rim.mjs --masks build/island/$tag.masks.json --out build/island/$tag.json >/dev/null
node tools/island/pack.mjs build/island/$tag.json build/island/$tag.isl >/dev/null
if [ $mode = base ]; then base=--base; else base=; fi
build/terrain_cli dump --desc build/island/$tag.isl --seed $seed --stream 0 $base --warp 0 --rivers 0 --caves 0 --sea-cliffs 0 --out build/island/$tag.dump
