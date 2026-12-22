#!/usr/bin/env bash
# Exports the other versions of creatures for the progress .blend files (tools/blender_cast_progress.py).
#   tools/blender_cast_progress_export.sh <genome id> ...      (ids: e_first rondo merodeador ...; default mouths = "today" come from blender-cast.sh)
# The sources are plain `git archive` copies of godot/ in build/blender-cast/src/<key> (never another worktree's files),
# made and imported on first use (delete build/blender-cast/src to refresh them or to free ~0.7 GB):
#   all-fixes = integrate/all-fixes, mouth = art/mouth-teeth, size = rules/espinodo-starter, coll = main with the merged collision fixes
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
BASE="$HERE/build/blender-cast"
JOBS="${JOBS:-2}"
export BASE
path_of() {
  for d in game/data game/data/starters data/creatures/canon; do
    [ -f "$HERE/godot/$d/$1.json" ] && { echo "res://$d/$1.json"; return; }
  done
}
one() {   # <key> <genome res path> <new mouth> <v3>
  [ -f "$BASE/src/$1/godot/${2#res://}" ] || return 0
  CPORE_NEW_MOUTH="$3" MOUTH_V3="$4" LIBGL_ALWAYS_SOFTWARE=1 timeout 300 nice -n 10 xvfb-run -a godot --rendering-driver opengl3 \
    --audio-driver Dummy --path "$BASE/src/$1/godot" --script res://devtools/tools/blender_cast_export.gd -- "$BASE/prog/$1" "" "$2" 2>&1 \
    | head -c 50000000 | grep -E "^EXPORT|BUILD FAILED|UNWRAP FAILED|SCRIPT ERROR" | cut -c1-60
}
export -f one
source_of() {   # <key> <git ref>
  local d="$BASE/src/$1"
  [ -d "$d/godot" ] && return 0
  mkdir -p "$d"
  git -C "$HERE" archive "$2" godot | tar -x -C "$d"
  mkdir -p "$d/godot/bin" "$d/godot/.godot"
  cp "$HERE"/godot/bin/*.so "$d/godot/bin/"
  echo 'res://cpore.gdextension' > "$d/godot/.godot/extension_list.cfg"
  cp "$HERE/godot/devtools/tools/blender_cast_export.gd" "$d/godot/devtools/tools/"
  timeout 400 nice -n 10 godot --headless --audio-driver Dummy --path "$d/godot" --import >/dev/null 2>&1
}
source_of all-fixes integrate/all-fixes
source_of mouth art/mouth-teeth
source_of size rules/espinodo-starter
source_of coll claude/v0.1-restore
mkdir -p "$BASE"/prog/{all-fixes,mouth,size,coll}
for id in "$@"; do
  p="$(path_of "$id")"
  echo "all-fixes $p 0 0"
  f="$HERE/godot/${p#res://}"
  # only a fauces (or the Pastor's romo) can wear the new mouth; other creatures would be identical
  if grep -q '"fauces"' "$f" || [ "$id" = a_grazer ]; then echo "mouth $p 1 1"; fi
  case "$id" in e_first) echo "size $p 0 0" ;; esac
  # "coll" = main with the collision fixes: the two moved parts and the stilt legs
  if [ "$id" = merodeador ] || [ "$id" = rondo ] || grep -q '"zanca"' "$f"; then echo "coll $p 0 0"; fi
done | xargs -P "$JOBS" -L1 bash -c 'one "$0" "$1" "$2" "$3"'
