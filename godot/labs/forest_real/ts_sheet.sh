#!/usr/bin/env bash
# Fast tree sheet on software GL: ts_sheet.sh out.jpg far|near|pine|bush
set -euo pipefail
cd "$(dirname "$0")"
export LIBGL_ALWAYS_SOFTWARE=1
export XDG_DATA_HOME="${TMPDIR:-/tmp}/cpore-ts-data" XDG_CONFIG_HOME="${TMPDIR:-/tmp}/cpore-ts-config" XDG_CACHE_HOME="${TMPDIR:-/tmp}/cpore-ts-cache"
timeout "${TMO:-240}" nice -n 10 xvfb-run -a -s "-screen 0 ${RES:-960x540}x24" \
 godot --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility \
 --resolution "${RES:-960x540}" --path . --script res://ts_sheet.gd -- "$@" < /dev/null 2>&1 | grep -a "TS_\|ERROR\|SCRIPT\|Parse\|error" || true
