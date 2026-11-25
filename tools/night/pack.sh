#!/bin/bash
# Flat static folder of the night sky lab: relative paths only, no external hosts. Usage: tools/night/pack.sh <outdir>
set -e
OUT="${1:?outdir}"; SRC="$(cd "$(dirname "$0")/../../web/gaitlab" && pwd)"; BIOME="$SRC/../biome"
mkdir -p "$OUT"
for f in nl_gen.js nl_shaders.js night_lab.js; do cp "$SRC/$f" "$OUT/$f"; done
cp "$BIOME/three.min.js" "$OUT/three.min.js"
sed 's#\.\./biome/three\.min\.js#three.min.js#' "$SRC/night_lab.html" > "$OUT/index.html"
if grep -E 'https?://' "$OUT/index.html" "$OUT/nl_gen.js" "$OUT/nl_shaders.js" "$OUT/night_lab.js" >/dev/null; then echo "external host found" >&2; exit 1; fi
du -cb "$OUT"/* | tail -1
