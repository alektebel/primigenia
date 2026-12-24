#!/usr/bin/env bash
# What goes beside the executable (A266.7): both readmes, credits, version; Linux also gets the icon and the menu entry, Windows the one-click bench.
#   tools/ship/package.sh <linux|windows> <folder> <version>
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); p=$1; to=$2; v=$3
for f in LEEME README; do
  sed "s/@VERSION@/$v/" "$here/package/$f.txt" > "$to/$f.txt"
  [ "$p" = windows ] && sed -i 's/$/\r/' "$to/$f.txt"
done
cp "$here/CREDITS.txt" "$to/CREDITS.txt"
if [ "$p" = linux ]; then cp "$here/package/primigenia.desktop" "$here/package/add-to-menu.sh" "$here/primigenia.png" "$to/"
else cp "$here/package/bench.bat" "$to/"; fi
if grep -l "PENDIENTE\|TO DO" "$to"/*.txt >&2; then echo "ship: WARNING: the readmes still have the address to send feedback pending (tools/ship/package/)" >&2; fi
