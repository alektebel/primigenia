#!/usr/bin/env bash
# Offline WL-B1 generation. Export a two-cell interpolation halo; final maps are 1024 m. No change to the frozen sim or game maps.
set -euo pipefail
cd "$(dirname "$0")/../.."
make build/terrain_cli build/island/star_f0.isl
cc -O2 -std=c99 -Wall -Wextra tools/forest_real/crop_refine.c -lm -o build/crop_refine
for spec in 'canyon -873.6,1092,1048' 'mesa -1653.6,-873.6,1048'; do
  read -r name crop <<< "$spec"
  out="godot/labs/forest_real/data/crops/$name"
  mkdir -p "$out"
  timeout 120 nice -n 10 build/terrain_cli crop --desc build/island/star_f0.isl --seed 1 --crop "$crop" --out "$out/source.crop"
  context="${crop%,*},4000"
  timeout 120 nice -n 10 build/terrain_cli crop --desc build/island/star_f0.isl --seed 1 --crop "$context" --out "$out/context.crop"
  gzip -n -9 -f "$out/context.crop"
  timeout 180 nice -n 10 build/crop_refine "$out/source.crop" "$out"
  for file in height.r32 sim.r32 control.u32 color.rgba8 flow.r8 rules.rgba8 strata.r32; do
    gzip -n -9 -f "$out/$file"
  done
done
