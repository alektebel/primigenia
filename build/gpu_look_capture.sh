#!/bin/bash
# FOR THE OWNER, on the real graphics card (Forward+). Agents must not run it: it opens a window. About 5 minutes; close the game first.
# Five places at 08:00, 11:00, 14:00 and 17:00 with the three looks. Result: a folder with one sheet per place (rows = hours, columns = clear, soft, rich),
# sheet-all.jpg with every place, and numbers.txt (brightness, how much of the creature is visible, GPU milliseconds).
cd "$(dirname "$0")/.." || exit 1
OUT="$PWD/build/gpu-look/$(date +%m%d-%H%M)"
mkdir -p "$OUT" build/gpu-user
export XDG_DATA_HOME="$PWD/build/gpu-user" XDG_CONFIG_HOME="$PWD/build/gpu-user"
unset CPORE_LIT CPORE_LOOK CPORE_HQ_SDFGI CPORE_HQ_FOG CPORE_HQ_TONEMAP LIBGL_ALWAYS_SOFTWARE
godot --rendering-method ${METHOD:-forward_plus} --audio-driver Dummy --resolution 1280x720 --path godot --script res://game/tests/valley_look_shots.gd -- \
  out="$OUT" quality=auto check=1 looks=clear,soft,rich zoom=default only=${ONLY:-nest,stream,herd,mound,ridge} hours=${HOURS:-8,11,14,17} 2>&1 | tee "$OUT/log.txt" | grep -a "^INFO\|^ok\|^FAIL\|look check"
grep -a "^INFO\|^ok\|^FAIL\|look check" "$OUT/log.txt" > "$OUT/numbers.txt"
command -v montage >/dev/null && montage "$OUT"/sheet-*-default.jpg -tile 1x -geometry +0+14 -quality 85 "$OUT/sheet-all.jpg"
if ls "$OUT"/sheet-*.jpg >/dev/null 2>&1; then echo "DONE: $OUT"; else echo "NO PICTURES: see $OUT/log.txt"; exit 1; fi
