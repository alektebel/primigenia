# first-loop-5 update: merge of main (7487c1ac) — result, 2026-12-09

Merge commit 1e7089f7 on `sim/first-loop-5`. Not merged into main. Main has moved on since (it now holds `combat/bite-beat-1` and `tools/eval-fight-courses`, tip b534bf06); see "Second merge" below.

## Numbers
- CP_STAGE_SNAPSHOT_VERSION **24**: main's 23 (species-id) and this branch's 22 (CR-1 roster) both change the struct layout, neither was released alone, so the merged format takes the next free number. Snapshots are exact-version, no migration.
- CP_STAGE_VERSION **8** (main 6, this branch 7).
- Events: unchanged (35 raid used; next free 40).

## Conflicts (24 files) and how each was resolved
- `core/src/stage_world.c`: one hunk in the wild-creature step. Both kept, order nest flee, song-duel hold (main), raid motion (this branch), grazer motion. Song first so a creature being sung to stays engaged even if it is a raider. This is the one ordering choice in the sim; no test touches both at once, so tests do not decide it (reading B: raid first, which would let a raider keep stealing during a song).
- `core/include/cpore/world.h`: snapshot 24 and stage 8, comment lists both histories.
- `Makefile`: `test:` takes main's list (species-id-test) plus this branch's `multifight-test`.
- `tests/test_nest.c`, `tests/test_pack.c`, `tests/test_song.c`: the pinned `CP_STAGE_SNAPSHOT_VERSION==` moved to 24 (a version pin, not a band).
- `godot/game/tests/test_world.gd` (no textual conflict, failed after the merge): pinned stage version 7 to 8.
- `godot/scenarios/creature/*.json` and `.cpstate` (cliff_crossing, crowd, dusk_meadow, far_meadow, flight_cliff, garfio_close, garfio_low_hp, nest_start, player_low_hp, water_edge; 20 files): took main's side, then re-saved all ten from their recipes with `godot/devtools/tools/regen_scenario.gd` (rebuilt from recipe at snapshot 24). Recorded hashes unchanged (the devtools test checks them).
- `godot/scenarios/creature/after_first_loop.*` (no conflict, but its snapshot was 22): re-saved by `make godot-first-loop-e2e` (seed 1 friend_first), same hash `04be7baa534446aa`, tick 5735.
- No file of `tools/loco/eval_protected.txt` conflicted or changed. DESIGN, STATUS, decisions, plans/alpha: no conflict, main's side.
- JSON note: `regen_scenario.gd` writes `"seed": 1.0` and `"terrain_version": 5.0` where the old files had integers; parsed identically.
- Goldens: `tests/golden/*` replay hashes match without regeneration (nothing to regenerate).

## Counts (software GL / headless, Dummy audio, nice, timeout)
- `make -k test`: exit 2, only failure `routes_test: tests/test_routes.c:79 ... Assertion failed` (the known seed-7 shard assertion). Seeds 1 and 42: "294/294 reached; each trajectory replayed identically". Every other C suite passed: nest_test, pack_test, multifight_test ("test_multifight: all passed"), song_test, species_id_test, faceoff, world, replay goldens ("world_cli replays match the golden hashes").
- `make godot-test`: **M0 tests: 4313 checks, 0 failures** (first run had 1 failure, the stage version pin above; rerun after the pin moved to 8).
- `make godot-devtools-test`: **devtools tests: 4215 checks, 0 failures**.
- `make godot-play-test`: **play test: 251 checks, 0 failures**.
- `make godot-first-quest-e2e`: **first quest e2e: 27 checks, 0 failures**.
- Six grey-box first-loop routes (`make godot-first-loop-e2e`): 71 + 70 + 70 + 71 + 70 + 71 = **423 checks, 0 failures**. Per route (tick): seed 1 friend_first raid 880 fight 1048 friend 2074 nest 3546 evolve 5655 hash 04be7baa534446aa; seed 1 nest_first evolve 5492 hash efa67c05f89d6372; seed 7 friend_first evolve 5625 hash 50a103b16564afcb; seed 7 nest_first evolve 5481 hash 652760ced76ab4d0; seed 42 friend_first evolve 5860 hash 9625651b29c89788; seed 42 nest_first evolve 6332 hash 18060001ebd8dcaf. All identical to the pre-merge result note.
- `python3 tools/decisions/check.py check`: `OK: 227 decisions, 785 rules, 0 stale citation(s) in code, 603 warning(s)`.
- `python3 tools/loco/eval_gate.py --quick`: **GATE PASS** (442 cases compared, baseline-74f4c3c6, 69 s). Newly broken: 0 in (a) player-met, (b) zoo, (c) random; fixed: 0; broken counts and plausibility identical to the baseline (58/0.461, 82/0.579, 235/0.528). Caveat: the baseline in this tree is main's older one; main has since re-taken baseline-f05a9d86 (bite), so the verdict must be repeated after the second merge. The eval was not changed and no baseline accepted.

## Balance bands
- FL3 (nest_test, 200 seeds per row): row0 1 foe 2 friends 100.0 % lost 0.000; row1 100.0 %; row2 3 foes 2 friends 65.0 % lost 0.110; row3 3 foes 3 friends 70.5 % lost 0.100; row4 1 foe alone 50.5 %; row5 1 foe alone with dodge 68.5 % (344 accepted dodges). "all six 200-seed balance bands and mean sibling loss <=0.7" passed.
- Pack (test_pack): starter alone 49.5 %, with one equal friend 76.0 %, idle player + friend 1.0 %, idle alone 0.0 %.
- No assertion was loosened.

## Behaviour changes
None intended beyond the union: main's song duel, species-id, rule cards, ship, eval tooling plus this branch's CR-1 roster, raid, help hook, quest bar, call glyphs. The six routes' hashes did not move.

## Stills (`docs/evidence/first-loop/update/`, taken by `godot/game/tests/first_loop_update_stills.gd`, seed 1, xvfb software GL)
- `prologue-quest-bar.jpg`: tick 0, paused. A parchment card top-left, "K Tareas", five pips (first one lit), title "Recupera tu huevo", hint "Detén al explorador. Golpéalo y recoge el huevo." (Spanish UI). The three siblings (Tara, Luma, Neri) with "Enviar a casa" at right, player in front, nest with egg in the middle, giant pass guard in the gap.
- `raid-ping.jpg`: tick 882, paused. Message "A raider scout is coming for an egg." at the bottom. On the minimap (top right, small) an orange ring pulses around the player marker.
- Observation: the ping is placed with `_target_pos(state, ev.by)` and the raid-start event has `by` 0, so it falls back to the player position, not the raider nest (the event carries the nest x,z). It reads fine here only because the player starts at home. Not changed.

## Second merge (main now has bite-beat-1)
A dry run of `git merge claude/v0.1-restore` (b534bf06) conflicts only in `godot/game/tests/play_test.gd` (aborted, not done). I expect these to move: FL3 balance rows (nest_test), pack bands (45.5 % alone / 79 % with a friend on the bite branch), multifight, the e2e fight start window 600-1200 and the six-route timings, the movement-eval gate against baseline-f05a9d86, and golden hashes for stage replays.

## Unverified
- Real-GPU look; the raid ping position at a non-home start; colour. Software GL only.
- Godot exit-time ObjectDB/resource leak messages remain in passing suites (as before).
- `godot-actions-test` and the 5-minute soak were not rerun.
- The song-first vs raid-first ordering is untested where both apply.
