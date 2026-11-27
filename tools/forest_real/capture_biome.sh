#!/usr/bin/env bash
# Run on a host that permits Xvfb sockets. Software GL only; never an RTX test.
# Captures forest r2 first for a same-machine baseline, then the new biome and dollies.
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
out="${1:-$root/docs/evidence/biome-look/mesa-1}"
mkdir -p "$out" "$out/forest-baseline" "$out/stills" "$out/sim-reference" "$out/light"
export LIBGL_ALWAYS_SOFTWARE=1
export FR_TIER=light
for script in bl_play bl_shoot bl_pop fr_shoot; do
  timeout 60 nice -n 10 godot --headless --audio-driver Dummy --rendering-driver opengl3 \
    --path godot/labs/forest_real --script "res://$script.gd" --check-only > "$out/$script-check.log" 2>&1
  if rg -q 'SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load script' "$out/$script-check.log"; then
    cat "$out/$script-check.log"
    exit 1
  fi
done
capture() {
  local script="$1"
  shift
  timeout 1800 nice -n 10 xvfb-run -a -s '-screen 0 1920x1080x24' godot \
    --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility \
    --path godot/labs/forest_real --resolution 1920x1080 --script "res://$script.gd" -- "$@"
}
FR_TIER=rtx capture fr_shoot "$out/forest-baseline" 1 2 3 4 5 6 7 8 > "$out/forest-baseline.log" 2>&1
# RTX atmosphere settings, Compatibility ignores Forward+ effects. Light tier is a separate comparison.
FR_TIER=rtx capture bl_shoot "$out/stills" 1 2 3 4 5 6 7 > "$out/stills.log" 2>&1
capture bl_shoot "$out/light" 1 4 > "$out/light.log" 2>&1
BL_SIM=1 FR_VEG=0 capture bl_shoot "$out/sim-reference" 5 7 > "$out/sim-reference.log" 2>&1
for band in pebbles plants blocks; do
  capture bl_pop "$out/dolly-$band" "$band" > "$out/dolly-$band.log" 2>&1
done
python3 tools/forest_real/biome_checks.py captures "$out"
# A human/agent must OPEN EVERY still and dolly frame/contact sheet, correct it,
# recapture, then run the metrics again. A numeric pass is not the look verdict.
