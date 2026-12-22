#!/usr/bin/env bash
# Regenerates build/blender-cast/criaturas.blend: every creature of the game, as the game builds it, in one Blender file.
#   tools/blender-cast.sh                      # export from this worktree, then assemble
#   BLENDER_CAST_WT=/path/to/worktree tools/blender-cast.sh   # export from another worktree (e.g. after merging the new mouths)
#   STILLS=1 tools/blender-cast.sh             # also render the check stills into docs/evidence/blender-cast/
#   SKIP_EXPORT=1 tools/blender-cast.sh        # only re-assemble from the GLBs already in build/blender-cast/glb
# Needs: godot 4.7 with the GDExtension (godot/bin, godot/.godot/extension_list.cfg: see the guide), xvfb-run, blender.
# Godot runs on software GL (never the GPU), silent, niced, one process per creature. Blender runs in the background (-b).
set -u
HERE="$(cd "$(dirname "$0")/.." && pwd)"
WT="${BLENDER_CAST_WT:-$HERE}"
OUT="${OUT:-$HERE/build/blender-cast}"
GODOT="${GODOT:-godot}"
BLENDER="${BLENDER:-blender}"
JOBS="${JOBS:-2}"
GLB="$OUT/glb"
mkdir -p "$GLB"

export_one() {   # <genome res path> <suffix> <mouth env>
  CPORE_NEW_MOUTH="$3" LIBGL_ALWAYS_SOFTWARE=1 timeout 300 nice -n 10 xvfb-run -a "$GODOT" --rendering-driver opengl3 \
    --audio-driver Dummy --path "$WT/godot" --script res://devtools/tools/blender_cast_export.gd -- "$GLB" "$2" "$1" 2>&1 \
    | head -c 50000000 | grep -E "^EXPORT|BUILD FAILED|UNWRAP FAILED|SCRIPT ERROR" | cut -c1-160
}
export -f export_one
export WT GLB GODOT

if [ -z "${SKIP_EXPORT:-}" ]; then
  rm -f "$GLB"/*.glb "$GLB"/*.json
  # the export script lives in this repo; put it in the other worktree for the run only
  if [ "$WT" != "$HERE" ]; then
    cp "$HERE/godot/devtools/tools/blender_cast_export.gd" "$WT/godot/devtools/tools/"
    trap 'rm -f "$WT/godot/devtools/tools/blender_cast_export.gd" "$WT/godot/devtools/tools/blender_cast_export.gd.uid"' EXIT
  fi
  # genome files: JSON with "parts" and "nodes" (not the combat variant)
  LIST=$(cd "$WT/godot" && python3 - <<'PY'
import glob, json
for f in sorted(glob.glob("game/data/*.json") + glob.glob("game/data/starters/*.json") + glob.glob("data/creatures/canon/*.json")):
    if "combat" in f:
        continue
    try:
        d = json.load(open(f))
    except Exception:
        continue
    if isinstance(d, dict) and "parts" in d and "nodes" in d:
        print("res://" + f)
PY
)
  { for g in $LIST; do echo "$g _ 0"; echo "$g _new 1"; done; } \
    | sed 's/ _ / "" /' | xargs -P "$JOBS" -L1 bash -c 'export_one "$0" "$1" "$2"' 
  # one retry, one at a time, for anything that did not come out (a loaded machine can hit the time limit)
  for g in $LIST; do
    n="$(basename "$g" .json)"
    [ -f "$GLB/$n.glb" ] || export_one "$g" "" 0
    [ -f "$GLB/$n.glb" ] || echo "MISSING $n"
    [ -f "$GLB/${n}_new.glb" ] || export_one "$g" _new 1
  done
  # the new-mouth file is kept only where it differs from the default one
  for n in "$GLB"/*_new.glb; do
    b="${n%_new.glb}.glb"
    if [ -f "$b" ] && cmp -s "$n" "$b"; then rm -f "$n" "${n%.glb}.json"; fi
  done
fi

"$BLENDER" -b --python "$HERE/tools/blender_cast_assemble.py" -- "$GLB" "$OUT/criaturas.blend"
ls -la "$OUT/criaturas.blend"
if [ -n "${STILLS:-}" ]; then
  mkdir -p "$HERE/docs/evidence/blender-cast"
  "$BLENDER" -b --python "$HERE/tools/blender_cast_assemble.py" -- "$GLB" "$OUT/unused.blend" --stills "$HERE/docs/evidence/blender-cast"
fi
