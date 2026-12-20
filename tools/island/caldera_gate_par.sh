#!/bin/bash
# ISL-C2: the caldera gate test, one process per body (at most 6 at once), outputs joined. About 3 minutes at load 20 (one process ~12 min).
#   tools/island/caldera_gate_par.sh [out.txt] [extra args: fragility seeds, sectors json]    (run `make build/caldera_gate_test` first)
# Each process repeats the header and the sector lines; the leak-margin lines come from the '6 legs arm low' process. Exit 1 when any body fails a gate.
set -u
OUT=${1:-docs/evidence/island/isl-c2/gate-test.txt}; shift || true
BIN=build/caldera_gate_test; ISL=godot/game/data/islands/caldera.isl; GATES=data/islands/caldera.gates.json
T=$(mktemp -d); trap 'rm -rf $T' EXIT
BODIES=("4 legs plain (starter)" "2 legs plain" "6 legs plain" "4 legs arm" "4 legs low sprawl" "6 legs arm low" "4 legs claws (light)" "2 legs claws" "6 legs claws" "4 legs tail" "6 legs arm" "4 legs arm low" "4 legs arm low tail" "4 legs claws arm" "8 legs plain" "3 legs plain" "4 legs hoof" "foot_gecko (cling)")
i=0; run=0
for b in "${BODIES[@]}"; do
  ( CALDERA_BODY="=$b" nice -n 10 $BIN $ISL $GATES "$@" > $T/$(printf %02d $i).txt 2>&1; echo $? > $T/$(printf %02d $i).rc ) &
  i=$((i+1)); run=$((run+1)); if [ $run -ge 6 ]; then wait -n; run=$((run-1)); fi
done; wait
{ echo "# ISL-C2 gate test, one process per body (tools/island/caldera_gate_par.sh), $(date -u +%F)"; for f in $T/*.txt; do echo; echo "######## $(basename $f .txt)"; cat $f; done; } > "$OUT"
bad=0; for f in $T/*.rc; do [ "$(cat $f)" != 0 ] && bad=1; done
grep -h "FAIL" "$OUT" | sort -u | head -40
echo "wrote $OUT; $([ $bad = 1 ] && echo 'GATE FAILURES' || echo 'all bodies pass their gates')"
exit $bad
