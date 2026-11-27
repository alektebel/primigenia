#!/usr/bin/env bash
# Software-only capture, full-quality density. Optional IDs after output path.
set -euo pipefail
cd "$(dirname "$0")"
export LIBGL_ALWAYS_SOFTWARE=1
export FR_VEG=1
export XDG_DATA_HOME="${TMPDIR:-/tmp}/cpore-ts-data"
export XDG_CONFIG_HOME="${TMPDIR:-/tmp}/cpore-ts-config"
export XDG_CACHE_HOME="${TMPDIR:-/tmp}/cpore-ts-cache"
# Check before launching a display. The runtime compile is checked in the capture log.
timeout 60 nice -n 10 godot --headless --audio-driver Dummy --rendering-driver opengl3 --path . --check-only --script res://ts_shoot.gd
# Record the wrapper PID; timeout owns and cleans up its Godot/Xvfb children.
timeout "${TMO:-1800}" nice -n 10 xvfb-run -a -s "-screen 0 ${RES:-960x540}x24" \
 godot --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility \
 --resolution "${RES:-960x540}" --path . --script res://ts_shoot.gd -- "$@" < /dev/null &
ts_capture_pid=$!
printf '%s\n' "$ts_capture_pid" > "${TMPDIR:-/tmp}/cpore-ts-capture.pid"
wait "$ts_capture_pid"
