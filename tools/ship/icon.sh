#!/usr/bin/env bash
# The game's icon from one of the candidates in tools/ship/icon/ (A266.7).   tools/ship/icon.sh huevo|cria|nido
# Writes godot/icon.png (256), godot/icon.ico (16 24 32 48 64 128 256) and tools/ship/primigenia.png (256, for the .desktop file).
# Up to 32 px the drawing is the `-small` one: fewer, bigger marks. Needs rsvg-convert and magick.
set -euo pipefail
cd "$(dirname "$0")/../.."
n=${1:?huevo, cria or nido}; d=tools/ship/icon; t=$(mktemp -d "${TMPDIR:-/tmp}/icon.XXXXXX"); trap 'rm -rf "$t"' EXIT
[ -f "$d/$n.svg" ] || { echo "icon: no $d/$n.svg" >&2; exit 1; }
for s in 16 24 32 48 64 128 256; do
  f=$d/$n.svg; [ "$s" -le 32 ] && f=$d/$n-small.svg
  rsvg-convert -w "$s" -h "$s" "$f" -o "$t/$s.png"
done
if [ "${2:-}" = sizes ]; then mkdir -p "$3"; for s in 16 32 48 256; do cp "$t/$s.png" "$3/$n-$s.png"; done; exit 0; fi   # icon.sh <name> sizes <dir>: only look at them
magick "$t"/{16,24,32,48,64,128,256}.png -strip godot/icon.ico
magick "$t/256.png" -strip godot/icon.png
cp godot/icon.png tools/ship/primigenia.png
echo "icon: $n"
