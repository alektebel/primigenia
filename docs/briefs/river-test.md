# Brief: every river ends (A125; advances the island-realism F/L gates)
Test only; do not change core/ generation, the frozen island or star_massif.island.json.
1. Find how rivers exist in the shipped field: authored channels (`river: 1`), computed drainage (flow_accum, carve_rivers, river_water) and the drawn/rendered water; say which the player sees.
2. New C test (tests/, Makefile target, part of `make test`): for the shipped Star massif, seed 1 and 2 more: follow each river downstream; it must end in the sea, a lake, or another river; no uphill step beyond a stated tolerance with its reason, no gaps in water, no cycles, no river ending in a pit or off the map. Also check the drawn water agrees with it.
3. Negative tests: a blocked river, a loop and a pit must fail.
4. If the real island fails: do not weaken the test or fix the island. Report each failure with coordinates, length, and a top-down JPG plus a ground view in docs/evidence/rivers/; leave the failing check in a separate non-gating target and say so.
