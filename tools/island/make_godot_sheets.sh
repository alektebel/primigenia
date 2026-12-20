#!/bin/bash
# ISL-C3: side-by-side sheets of the Godot software-GL stills: greybox | round 1 | round 2 | round 3 (a missing panel is a grey card saying so).
#   tools/island/make_godot_sheets.sh <stills dir> <round-1 stills dir> <outdir>
# stills dir holds gbg-<view>.jpg (greybox), r2g-<view>.jpg or curg-<view>.jpg (round 2), r3-<view>.jpg (round 3); round-1 dir holds caldera-<view>.jpg (round 1's own stills).
set -u
S=$1; R1=$2; O=$3; mkdir -p "$O"
panel() {   # file label out
  if [ -f "$1" ]; then ffmpeg -hide_banner -loglevel error -y -i "$1" -vf "scale=640:360,drawtext=text='$2':x=10:y=8:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.6:boxborderw=5" "$3"
  else ffmpeg -hide_banner -loglevel error -y -f lavfi -i "color=c=0x303030:s=640x360" -vf "drawtext=text='$2 (not rendered)':x=20:y=170:fontsize=22:fontcolor=white" -frames:v 1 "$3"; fi
}
T=$(mktemp -d)
for v in nest-N nest-E nest-S nest-W valley-floor pass-guard-out caldera-floor-back foot-north foot-east foot-south crest-north crest-east crest-south; do
  g=$S/gbg-$v.jpg; r2=$S/r2g-$v.jpg; [ -f "$r2" ] || r2=$S/curg-$v.jpg; r1=$R1/caldera-$v.jpg; r3=$S/r3-$v.jpg
  panel "$g" "greybox" $T/a.jpg; panel "$r1" "round 1" $T/b.jpg; panel "$r2" "round 2" $T/c.jpg; panel "$r3" "round 3" $T/d.jpg
  ffmpeg -hide_banner -loglevel error -y -i $T/a.jpg -i $T/b.jpg -i $T/c.jpg -i $T/d.jpg -filter_complex "[0][1]hstack[t];[2][3]hstack[u];[t][u]vstack" -q:v 3 "$O/$v.jpg"
done
rm -rf $T; ls "$O"
