#!/usr/bin/env bash
# SHIP-1: one command, both builds. `make ship` runs this.
#   build/ship/primigenia-linux/    + primigenia-linux.zip
#   build/ship/primigenia-windows/  + primigenia-windows.zip
# Needs (outside the repo): godot 4.7.2 + its export templates, godot-cpp (4.7), scons, llvm-mingw (or any
# x86_64-w64-mingw32 compiler), gcc, rsync, python3. Override with the env vars below.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT"

# Godot's own folders for this build: every run below (import, exports, the probe) keeps its settings, logs and caches here and never opens the player's
# (~/.local/share/primigenia, ~/.local/share/godot, ~/.config/godot, ~/.cache/godot). A run in the real ones rotates the player's logs away. The export templates are
# only read, through a link.
GHOME=$ROOT/build/ship/work/godot-home
mkdir -p "$GHOME/data/godot" "$GHOME/config" "$GHOME/cache"
ln -sfn "$HOME/.local/share/godot/export_templates" "$GHOME/data/godot/export_templates"
export XDG_DATA_HOME=$GHOME/data XDG_CONFIG_HOME=$GHOME/config XDG_CACHE_HOME=$GHOME/cache

GODOT=${GODOT:-godot}
GODOT_CPP=${GODOT_CPP:-/home/diego/Desarrollo/cpore-wt/_agent/godot-cpp}
SCONS=${SCONS:-/home/diego/Desarrollo/cpore-wt/_agent/godot-venv/bin/scons}
MINGW_BIN=${MINGW_BIN:-$HOME/.local/opt/llvm-mingw/bin}
JOBS=${JOBS:-4}
VERSION=${VERSION:-0.1.0-alpha}
OUT=$ROOT/build/ship
WORK=$OUT/work

fail() { echo "ship: $*" >&2; exit 1; }
command -v "$GODOT" >/dev/null || fail "godot not found (set GODOT)"
[ -d "$GODOT_CPP/src" ] || fail "godot-cpp not found at $GODOT_CPP (set GODOT_CPP)"
[ -x "$SCONS" ] || SCONS=$(command -v scons) || fail "scons not found (set SCONS)"
TPL=$HOME/.local/share/godot/export_templates/$("$GODOT" --version | sed -E 's/^([0-9.]+)\.([a-z]+)\..*/\1.\2/')
[ -f "$TPL/linux_release.x86_64" ] && [ -f "$TPL/windows_release_x86_64.exe" ] || fail "export templates missing in $TPL"
if command -v x86_64-w64-mingw32-gcc >/dev/null; then WCC=x86_64-w64-mingw32-gcc; WAR=x86_64-w64-mingw32-ar
else
  [ -x "$MINGW_BIN/x86_64-w64-mingw32-clang" ] || fail "no mingw compiler (set MINGW_BIN)"
  export PATH=$MINGW_BIN:$PATH; WCC=x86_64-w64-mingw32-clang; WAR=llvm-ar
fi
WINLLVM=no; case $WCC in *clang) WINLLVM=yes;; esac

mkdir -p "$OUT" "$WORK"
# godot-cpp builds in its own tree: work on a copy so the shared one stays untouched.
rsync -a --delete --exclude=bin --exclude='*.os' --exclude='.git' --exclude='.sconsign*' "$GODOT_CPP/" "$WORK/godot-cpp/"
export GODOT_CPP=$WORK/godot-cpp
export CPORE_PREFIX_MAP=$ROOT   # no builder paths in the shipped binaries
PM="-ffile-prefix-map=$ROOT=."
PROFILE=$ROOT/godot/extension/build_profile.json
mkdir -p godot/bin
rm -f godot/bin/libcpore.*template_release* godot/extension/*.os

rm -rf build/ship/linux build/ship/win   # always a clean core build: make does not track the forced header
echo "== 1/5 Linux: core + extension (release, glibc symbols pinned to 2.2.5)"
nice -n 10 make -j"$JOBS" BUILD=build/ship/linux CC="gcc $PM -include $ROOT/tools/ship/glibc_compat.h" build/ship/linux/libcpore.a
CPORE_FORCE_INCLUDE=$ROOT/tools/ship/glibc_compat.h CPORE_LIB=../../build/ship/linux/libcpore.a nice -n 10 "$SCONS" \
  -C godot/extension -j"$JOBS" target=template_release build_profile="$PROFILE"

echo "== 2/5 Windows: core + extension (release, $WCC)"
nice -n 10 make -j"$JOBS" BUILD=build/ship/win CC="$WCC $PM" AR=$WAR build/ship/win/libcpore.a
CPORE_LIB=../../build/ship/win/libcpore.a nice -n 10 "$SCONS" -C godot/extension -j"$JOBS" platform=windows arch=x86_64 \
  use_mingw=yes use_llvm=$WINLLVM target=template_release build_profile="$PROFILE"

echo "== 3/5 editor-side debug extension (the editor parses the scripts with it)"
nice -n 10 make -j"$JOBS" build/libcpore.a
CPORE_LIB=../../build/libcpore.a nice -n 10 "$SCONS" -C godot/extension -j"$JOBS" target=template_debug build_profile="$PROFILE"
mkdir -p godot/.godot
echo 'res://cpore.gdextension' > godot/.godot/extension_list.cfg
nice -n 10 timeout 900 "$GODOT" --headless --audio-driver Dummy --path godot --import >"$OUT/import.log" 2>&1 || { tail -20 "$OUT/import.log"; fail "import failed"; }

echo "== 4/5 export"
rm -rf "$OUT/primigenia-linux" "$OUT/primigenia-windows"
mkdir -p "$OUT/primigenia-linux" "$OUT/primigenia-windows"
nice -n 10 timeout 900 "$GODOT" --headless --audio-driver Dummy --path godot --export-release "Linux" "$OUT/primigenia-linux/primigenia.x86_64" >"$OUT/export-linux.log" 2>&1 || { tail -30 "$OUT/export-linux.log"; fail "Linux export failed"; }
nice -n 10 timeout 900 "$GODOT" --headless --audio-driver Dummy --path godot --export-release "Windows Desktop" "$OUT/primigenia-windows/primigenia.exe" >"$OUT/export-windows.log" 2>&1 || { tail -30 "$OUT/export-windows.log"; fail "Windows export failed"; }
grep -l 'ERROR' "$OUT"/export-*.log 2>/dev/null && echo "ship: export logs contain ERROR lines, read them" >&2 || true

for p in linux windows; do          # is everything the game opens in the package? (a raw file of a kind that include_filter does not name is left out without a word)
  python3 -I "$ROOT/tools/ship/check_pack.py" "$OUT/primigenia-$p/primigenia.pck" || fail "the $p package lacks files the game opens"
  nice -n 10 timeout 300 "$GODOT" --headless --audio-driver Dummy --main-pack "$OUT/primigenia-$p/primigenia.pck" --script "$ROOT/tools/ship/pack_probe.gd" >"$OUT/probe-$p.log" 2>&1 || { grep "FAIL\|ERROR" "$OUT/probe-$p.log"; fail "the $p package does not open its own files"; }
done

echo "== 5/5 zip"
[ -f "$ROOT/tools/ship/CREDITS.txt" ] || fail "tools/ship/CREDITS.txt missing (licences and credits ship in both packages)"
for p in linux windows; do
  "$ROOT/tools/ship/package.sh" "$p" "$OUT/primigenia-$p" "$VERSION"
  printf 'Primigenia %s (%s)\nbuilt %s from %s\n' "$VERSION" "$p" "$(date -u +%F)" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" > "$OUT/primigenia-$p/VERSION.txt"
  rm -f "$OUT/primigenia-$p.zip"
  python3 -I "$ROOT/tools/ship/zipdir.py" "$OUT/primigenia-$p" "$OUT/primigenia-$p.zip"
done
# Variant for the owner to judge the new skull mouths (look only; sim hashes are identical): the Linux package again with
# `new_mouth.txt` next to the executable. godot/creature/exemplars.gd reads it in release builds; the committed switch stays false.
rm -rf "$OUT/primigenia-linux-bocas" "$OUT/primigenia-linux-bocas.zip"
cp -a "$OUT/primigenia-linux" "$OUT/primigenia-linux-bocas"
echo "1" > "$OUT/primigenia-linux-bocas/new_mouth.txt"
printf 'Primigenia %s (linux, new skull mouths ON)\nbuilt %s from %s\n' "$VERSION" "$(date -u +%F)" "$(git rev-parse --short HEAD 2>/dev/null || echo unknown)" > "$OUT/primigenia-linux-bocas/VERSION.txt"
python3 -I "$ROOT/tools/ship/zipdir.py" "$OUT/primigenia-linux-bocas" "$OUT/primigenia-linux-bocas.zip"
ls -l "$OUT"/*.zip
if strings -a "$OUT"/primigenia-*/libcpore.* | grep -q "$HOME"; then echo "ship: WARNING: a shipped library still contains $HOME" >&2; fi
echo "ship: done"
