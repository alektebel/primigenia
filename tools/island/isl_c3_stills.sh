#!/bin/bash
# ISL-C3: Godot software-GL stills of one tree, one process, sequential (the machine is shared; never the GPU, never audio).
#   tools/island/isl_c3_stills.sh <worktree> <greybox|caldera> <tag> <grey|dressed> <outdir> <spots,comma,separated>
# Writes <outdir>/<tag>-<spot>.jpg and <outdir>/<tag>.log; the pid of the godot process is in <outdir>/<tag>.pid.
set -u
TREE=$1; ISL=$2; TAG=$3; LOOK=$4; OUT=$5; SPOTS=$6
mkdir -p "$OUT"; cd "$TREE/godot" || exit 2
CPORE_LIT=1 LIBGL_ALWAYS_SOFTWARE=1 timeout 7000 xvfb-run -a nice -n 10 godot --audio-driver Dummy --path . --rendering-driver opengl3 --resolution 1280x720 \
  --script res://devtools/tools/isl_c_stills.gd -- island=$ISL look=$LOOK out=$OUT tag=$TAG spots=$SPOTS aniso=0 settle=2 > "$OUT/$TAG.log" 2>&1 < /dev/null &
echo $! > "$OUT/$TAG.pid"; wait $!
