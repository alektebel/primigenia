# QA-1 result: the tests that are red on main

## Handoff (kept current)
Worktree `/home/diego/Desarrollo/cpore-wt/red-tests`, branch `fix/red-tests`. GDExtension built there (`make godot`). Aux worktree already removed.
Done and committed: routes seed 7 fixture re-exported (seed 42 passes 294/294 on main code; seed 7 rerun after the fixture is NOT yet confirmed); stats tile probe and test fixed (330 checks, only the 100 ms wall-clock check red under load 40; rerun when quiet).
Diagnosed, not fixed: godot-actions-test 555 checks, 2 fail (Zancuda spit bone speed 25.2 > 25; Garfio charge chain joint -0.043 < -0.04); already red at 489/2 before bite-jaw (2026-12-09), green around 2026-11-27 (fl7-validation); not bisected yet.
Running when this was written (pids not recorded by me, tool background jobs): `routes_test --island star 7` (verify fixture) and `nest_family_test` (output in the task output files). Both die with the machine; just rerun.
Not started: routes seed 1 alone (timed out at 600 s under load), six-route first_loop_e2e on main and on `game/alpha-no-dead-ends` (make godot-first-loop-e2e uses seed=N order=friend_first|nest_first; use a detached second worktree `red-tests-aux`), nest_family_test analysis.
Next step: rerun `./build/routes_test --island star 7`, then `star 1`; then bisect the actions test; then nest_family; then e2e.

## Table
| Test | Cause | Class | State |
|---|---|---|---|
| routes_test seed 7 (`tests/test_routes.c:79`) | first bad commit 5eb39fa4 (faceoff-2: CP_STAGE_VERSION bump). Shard placement starts from `hash(field_hash)`, and the field hash mixes the stage version, so every version bump can move the shards; seeds 1 and 42 kept theirs by luck, seed 7 moved (shard-1 206,6.6 -> 131,131). The fixture was never re-exported | b (stale fixture after a deliberate version bump) | fixed: `tests/routes/star-seed7.{json,txt}` re-exported (only the five shards changed) |
| test_stats_tile (3) | (1) probe and test reference sprint the Merodeador 19.5 m/s from the origin of the 200 m flat field: it hits the edge, the bar stops draining; tile read 10.3 s (true 10.0), reference 30.0 s. (2) label check formatted the reference number, not the tile's, and the two settle on different ticks (Starter C walk 1.90495 vs 1.90508) | (1) a (tool bug in `stats_probe.gd`, and the same in the test reference), (2) b (brittle assertion) | fixed |
| test_stats_tile "probe under 100 ms" | wall clock: 41 ms alone, 209-295 ms at load 40 | c | see rerun |
