#!/bin/bash
# Software GL stills for layout checks only (no SDFGI / volumetric fog / SSAO / glow: Compatibility renderer).
# usage: run.sh <out dir> [preset ids] ; env RES=1280x720 FR_VEG=0 FR_TIER=light
RES=${RES:-960x540}
cd "$(dirname "$0")"
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout ${TMO:-900} xvfb-run -a -s "-screen 0 ${RES}x24" godot --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility --resolution $RES --path . --script res://fr_shoot.gd -- "$@" 2>&1 | grep -v "^  \|V-Sync\|^Godot Engine\|^OpenGL\|Screen-space AA\|TAA is only"
