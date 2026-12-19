# QA-1 result: the tests that are red on main

## Handoff (kept current)
Worktree `/home/diego/Desarrollo/cpore-wt/red-tests`, branch `fix/red-tests`. GDExtension built there (`make godot`).
Done so far (committed): routes seed 7 fixture re-exported; stats tile probe and test fixed.
Open: routes seed 1/42 full runs (load made seed 1 time out at 600 s), actions test, nest_family_test, six e2e routes on main and on `game/alpha-no-dead-ends`.
To resume: read the table below and continue with the first row marked "open".

## Table
| Test | Cause | Class | State |
|---|---|---|---|
| routes_test seed 7 (`tests/test_routes.c:79`) | first bad commit 5eb39fa4 (faceoff-2: CP_STAGE_VERSION bump). Shard placement starts from `hash(field_hash)`, and the field hash mixes the stage version, so every version bump can move the shards; seeds 1 and 42 kept theirs by luck, seed 7 moved (shard-1 206,6.6 -> 131,131). The fixture was never re-exported | b (stale fixture after a deliberate version bump) | fixed: `tests/routes/star-seed7.{json,txt}` re-exported (only the five shards changed) |
| test_stats_tile (3) | (1) probe and test reference sprint the Merodeador 19.5 m/s from the origin of the 200 m flat field: it hits the edge, the bar stops draining; tile read 10.3 s (true 10.0), reference 30.0 s. (2) label check formatted the reference number, not the tile's, and the two settle on different ticks (Starter C walk 1.90495 vs 1.90508) | (1) a (tool bug in `stats_probe.gd`, and the same in the test reference), (2) b (brittle assertion) | fixed |
| test_stats_tile "probe under 100 ms" | wall clock: 41 ms alone, 209-295 ms at load 40 | c | see rerun |
