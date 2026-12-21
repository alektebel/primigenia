#!/bin/bash
# usage: ears_family.sh <outdir> [size]  : stills of the whole family on the neutral head (old first), 3 at a time
cd "$(dirname "$0")/../.."
OUT=$1; SZ=${2:-600}
rm -rf $OUT; mkdir -p $OUT
for l in old round pointed long leaf small droop tufted; do
 O=false; L=$l; [ $l = old ] && { O=true; L=""; }
 echo "{\"out\":\"$PWD/$OUT/$l\",\"id\":\"family\",\"look\":\"$L\",\"old\":$O,\"segment\":\"stills\",\"size\":[$SZ,$SZ]}" > $OUT/j-$l.json
 tools/media/ears_run.sh $PWD/$OUT/j-$l.json $OUT/$l.log &
 [ $(jobs -r | wc -l) -ge 3 ] && wait -n
done; wait
