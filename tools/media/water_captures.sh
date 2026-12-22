#!/bin/bash
# Sequential software-GL captures for the water page. Logs in build/water/logs.
cd "$(dirname "$0")/../../godot" || exit 1
M=../build/parts-review/agua/media
V=../build/water/valley
L=../build/water/logs
mkdir -p $M $V $L
run() { LIBGL_ALWAYS_SOFTWARE=1 nice -n 10 timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 24 --resolution 1280x720 --path . "$@" 2>&1 | head -c 20000000; }
for step in "$@"; do
  case $step in
    valley_*) v=${step#valley_}; clip=0; [ "$v" = "c" ] && clip=72; [ "$v" = "a" ] && clip=72
       CPORE_WATER=$v run --script res://devtools/water_ab/valley_shots.gd -- $V $v $clip > $L/valley_$v.log; echo "valley $v exit ${PIPESTATUS[0]}";;
    stills) run --script res://devtools/water_ab/capture.gd -- $M stills > $L/stills.log; echo "stills exit $?";;
    split) run --script res://devtools/water_ab/capture.gd -- $M split > $L/split.log; echo "split exit $?";;
    streamstills) run --script res://devtools/water_ab/capture.gd -- $M stills a,c,d 0 3 > $L/streamstills.log; echo "streamstills exit $?";;
    clips) run --script res://devtools/water_ab/capture.gd -- $M clips a,b,c,d 96 > $L/clips.log; echo "clips exit $?";;
  esac
done
echo ALL DONE
