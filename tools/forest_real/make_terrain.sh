#!/bin/bash
# Regenerates godot/labs/forest_real/data/terrain/*: usage make_terrain.sh [seed] [droplets]
set -e
here="$(cd "$(dirname "$0")" && pwd)"
out="$here/../../godot/labs/forest_real/data/terrain"
tmp="$(mktemp -d)"
cc -O2 -o "$tmp/terrain_gen" "$here/terrain_gen.c" -lm
mkdir -p "$out"
nice -n 10 "$tmp/terrain_gen" "$tmp" "${1:-1126}" "${2:-2000000}"
for f in height.r32 control.u32 color.rgba8 flow.r8 water_level.r32 water_flow.rgb8; do gzip -9 -c "$tmp/$f" > "$out/$f.gz"; done
cp "$tmp/stream.txt" "$tmp/meta.txt" "$out/"
python3 -I -c "
from PIL import Image
Image.open('$tmp/hill.ppm').resize((1024,1024)).save('$out/hill.jpg', quality=80)"
rm -rf "$tmp"
