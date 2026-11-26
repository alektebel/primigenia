#!/bin/bash
# usage: run.sh <look> <layers|today> <out dir> [shot ids] ; env RES=960x540
RES=${RES:-960x540}
cd "$(dirname "$0")"
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1500 xvfb-run -a -s "-screen 0 ${RES}x24" godot --audio-driver Dummy --rendering-driver opengl3 --resolution $RES --path . --script res://${SCRIPT:-fl_shoot.gd} -- "$@" 2>&1 | grep -v "^  \|V-Sync\|^Godot Engine\|^OpenGL"
