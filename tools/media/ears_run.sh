#!/bin/bash
# usage: ears_run.sh <job.json> <log>   (software GL, silent, one Godot run of devtools/tools/orejas.gd)
cd "$(dirname "$0")/../.."
LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1500 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path godot --script res://devtools/tools/orejas.gd -- "$1" > "$2" 2>&1
