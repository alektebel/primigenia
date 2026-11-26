#!/bin/bash
# Restores the full add-ons into godot/labs/forest_real/addons/ (the repo keeps Terrain3D trimmed to the Linux x86_64 libs, no editor brushes).
# usage: fetch_addons.sh   (needs curl, unzip)
set -e
dest="$(cd "$(dirname "$0")/../../godot/labs/forest_real" && pwd)/addons"
tmp="$(mktemp -d)"
curl -sL -o "$tmp/t3d.zip" https://github.com/TokisanGames/Terrain3D/releases/download/v1.1.0-stable/Terrain3D_v1.1.0-stable.zip
curl -sL -o "$tmp/sky.zip" https://github.com/TokisanGames/Sky3D/releases/download/v2.1.0/Sky3D_v2.1.0.zip
unzip -q -o "$tmp/t3d.zip" 'addons/*' -d "$tmp/t3d"
unzip -q -o "$tmp/sky.zip" 'addons/*' -d "$tmp/sky"
mkdir -p "$dest"
cp -r "$tmp/t3d/addons/terrain_3d" "$dest/"
cp -r "$tmp/sky/addons/sky_3d" "$dest/"
rm -rf "$tmp"
echo "addons restored in $dest"
