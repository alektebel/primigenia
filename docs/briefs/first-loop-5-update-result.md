# first-loop-5 update: merge of main (7487c1ac) — result, 2026-12-09

Two merges on `sim/first-loop-5`, neither into main: the first of main 7487c1ac (1e7089f7), the second of main b534bf06 (bite beat, foe wind-up 6 ticks, foe bite x1.55, eval baseline f05a9d86). Sections 1 to 8 below are the first merge; the second merge is the last section ("SECOND MERGE").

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
- Observation (first merge, fixed after it, see below): the ping used `_target_pos(state, ev.by)` and the raid-start event has `by` 0, so it fell back to the player position.

## Unverified
- Real-GPU look; the raid ping position at a non-home start; colour. Software GL only.
- Godot exit-time ObjectDB/resource leak messages remain in passing suites (as before).
- `godot-actions-test` and the 5-minute soak were not rerun.
- The song-first vs raid-first ordering is untested where both apply.

# SECOND MERGE (main b534bf06) and the follow-ups the coordinator asked for

Commits on the branch: raid ping + song test (97f65aa2), the merge, `play_test.gd` taken as main's file, nest-test fuzz golden re-recorded, stills.

## Follow-ups
1. Sim order kept: nest flee, song hold, raid motion, grazer motion. New C test `fl3_song_over_raid` in `tests/test_nest.c`: raid_setup seed 7, AI on, the first sortie raider is walked to x <= 52, the player stands 12 m beside it (outside its home territory so it is not hostile), song on. Asserted: it is the singer and `cp_stage_song_holds`; over 60 ticks its distance to HOME shrinks by less than 1.5 m (free it would be 12 m or more), the raid stays in `CP_RAID_HOME`, no egg taken, no bond; song off: it is no longer held and in the next 60 ticks it closes at least 6 m on HOME with the raid still HOME (the raid rule takes it again; it does not leave). Passes before and after the second merge (checked with the balance function skipped, see below).
2. Raid ping: fixed in the Godot layer only (`godot/game/stage/stage_ui.gd`): the event already carries the raider mound as `x`,`z` (`event(...,n->x,n->z)` in `stage_nest.c`), so the ping uses `Vector2(ev.x, ev.z)`. No event id, no snapshot change. Verified: seed 1, tick 882, ping = (-57.98, -47.58) = `first_loop_sites.raider.pos`, player at (0,0). The new still shows the ring on the orange raider-nest icon, off the player marker.

## Merge
- Conflict: only `godot/game/tests/play_test.gd`. Both sides fixed the same enemy wind-up check; I first resolved by hand and the file did not parse (`names` undeclared), so the file is now exactly main's (this branch had no other addition in it). Protected eval files, DESIGN, STATUS, decisions, plans/alpha: main's side, nothing to resolve.
- Goldens: main regenerated `tests/golden/world-*.hashes` and `world-debug-42.log` for the bite change; they came in with the merge and the replay check passes ("world_cli replays match the golden hashes"). I regenerated nothing there.
- Scenarios: none re-saved. The ten curated scenarios and `after_first_loop` load and rebuild (devtools 4339/0). The seed-1 route re-saved nothing that differs in git (clean tree).
- One golden of this branch re-recorded by hand: the 10 000-tick no-nest fuzz hashes in `tests/test_nest.c` t1 (seeds 1/7/42). Proof it is only the bite knobs: with `cp_combat_set_foe_bite_windup(3)` and `cp_combat_set_foe_bite_damage(1.0)` the old values are reproduced exactly. New: seed 1 `0xb167a58bd35698b6 / 0x4c447aeb1ebde1c6`, seed 7 `0xe0855f49c1ef7c2d / 0xc0d95ad42f88f1d7`, seed 42 `0xbdca3a0bc7d62088 / 0xa5c0d4b336f56e42`. It was hidden behind the balance abort in `make test` (nest_test aborts at fl3_balance before t1).
- Numbers unchanged: snapshot 24, CP_STAGE_VERSION 8.

## Counts (second merge)
- `make -k test`: exit 2. `nest-test` aborts: `tests/test_nest.c:649: fl3_balance: Assertion 'wins[4]>=80&&wins[4]<=120&&wins[5]-wins[4]>=20' failed.` Everything else passed. Because `test` depends on nest-test, make skipped the final recipe lines; I ran those lines by hand: all passed except routes: `Result: 294/294 reached; each trajectory replayed identically` for seeds 1 and 42, and the known `tests/test_routes.c:79` assertion (seed 7). With the balance function skipped, the rest of `test_nest` passes (including the new song test and the fuzz golden).
- `godot-test`: `M0 tests: 4313 checks, 0 failures`.
- `godot-devtools-test`: `devtools tests: 4339 checks, 0 failures`.
- `godot-play-test`: `play test: 251 checks, 0 failures` (after taking main's file).
- `godot-actions-test`: `actions tests: 555 checks, 2 failures`: `FAIL: Zancuda spit: max bone speed 25.2 rad/s < 25` and `FAIL: Garfio charge: no chain joint under the ground (-0.043, rest 0.128)` (the two known on main).
- `godot-first-quest-e2e`: `first quest e2e: 27 checks, 0 failures`.
- `decisions check`: `OK: 227 decisions, 785 rules, 0 stale citation(s) in code, 603 warning(s)` (first merge; unchanged tree for decisions).
- `eval_gate.py --quick` against `baseline-f05a9d86`: **GATE PASS**, 442 cases compared, 85 s. Newly broken: 0 in (a) player-met (58 broken, plausibility 0.461, same as baseline), 0 in (b) zoo (82, 0.579), 0 in (c) random (235, 0.528); fixed 0. Not accepted, eval not touched.
- Six grey-box first-loop routes (`make godot-first-loop-e2e`, exit 2): **3 of 6 did not finish and 3 finished with failures.**
  - seed 1 friend_first: 70 checks, 1 failure (evolution pacing 5400-7200): evolve 4438, hash 25b96de3b5dac1c1.
  - seed 1 nest_first: 69 checks, 2 failures (first friend pacing 1800-3600, recruit pacing 3000-4800): friend 3899, recruit 5091, evolve 5518, hash be86283094002f44.
  - seed 7 friend_first, seed 7 nest_first, seed 42 friend_first: the player died at the raider mound (`first_loop nest ... broken=no ... deaths=1 lineage_ended=true`, bites ordered 12 / 1 / 2), then FAIL "raider mound breaks with siblings", "broken mound discovers pua", "broken mound grants 25 DNA", "FL5 nest broken by tick 6600", then the wall-clock guard (tick 3098 / 1706 / 2629). No summary line, so no check count. Seed 7 friend_first was rerun alone on a quiet machine with the same result, so it is not load.
  - seed 42 nest_first: 70 checks, 1 failure (evolution pacing): evolve 4270, hash fc1403efcc4c2c7b.
  - Before the merge: 423 checks, 0 failures, evolve 5655 / 5492 / 5625 / 5481 / 5860 / 6332.

## Balance, before (first merge) and after (second merge)
FL3 raid rows (`nest_test`, 200 seeds; foes, friends, dodge; win %, sibling loss per run):
| row | before | after |
|---|---|---|
| 0: 1 foe (scout), 2 friends | 100.0 %, 0.000 | 100.0 %, 0.000 |
| 1: 1 foe, 2 friends | 100.0 %, 0.000 | 98.5 %, 0.000 |
| 2: 3 foes, 2 friends | 65.0 %, 0.110 | 64.0 %, 0.025 |
| 3: 3 foes, 3 friends | 70.5 %, 0.100 | 74.0 %, 0.005 |
| 4: 1 foe, no friend | 50.5 % | **90.5 %** (assert 80-120 wins of 200 = 40-60 %: FAILS) |
| 5: 1 foe, no friend, dodge | 68.5 % (344 dodges) | 98.5 % (491 dodges) (assert row5 - row4 >= 20 wins: 16: FAILS) |
Foe charge tells counted in row 4: 392 before, 14 after.
Pack (`pack_test`): before alone 49.5 %, with one equal friend 76.0 %, idle player + friend 1.0 %, idle alone 0.0 %. After: 45.5 %, 79.0 %, 0.0 %, 0.0 %. The pack assertions pass (main's tuning).
Multifight: all assertions pass (the 8-fighter tick under 50 us, wind-up rules, rosters).

### The failing band, left failing, and the lever
Measured with the process-wide dev knobs in a scratch copy of the balance function (nothing committed), rows 4 / 5 win %: wind-up 3 + bite x1.0 (the old values) 50.5 / 68.5 (reproduces the old table); 6 + x1.0 50.5 / 69.5 (all six FL3 asserts hold: rows 2 and 3 at 50.0 / 70.0); 6 + x1.15 58.0 / 99.5; 6 + x1.3 44.5 / 92.5; 6 + x1.5 95.0 / 100.0; 6 + x1.55 (main) 90.5 / 98.5; 3 + x1.55 0.5 / 23.5. So the wind-up of 6 does no harm to FL3; the bite factor does, and not monotonically (a cliff near 1.57 on main too).
Smallest lever: `CB_FOE_BITE_DAMAGE` (1.55). At x1.0 all six FL3 rows pass; at x1.3 all six FL3 asserts also pass (row 4 44.5 %, row 5 92.5 %, row 3 76.5 %), but x1.15 misses row 3 by one win (69.5 % = 139, needs 140). I did not measure main's pack and faceoff bands at those values, which main tuned at x1.55.
The first-loop bot confirms it. Seed 1 and 7 friend_first with wind-up 6 and bite x1.0: seed 1 passes all 69 checks, 0 failures (evolve 5662, hash 911f2b28627467a8); seed 7 breaks the mound and passes except recruit pacing (recruit 5121, band 3000-4800), evolve 6268. With bite x1.3 the player still dies at the seed 7 mound and seed 1 is only at evolve 5060 (below 5400). So the e2e deaths come from the x1.55 bite on the raider guards; x1.0 is the value that restores them, x1.3 does not.
Expected from this branch to move further: the nest-fight length (CR-1) and mound survival depend on the same knob.

## Prologue timing (item 7)
First loop quest end = evolution at the nest. Seed 1 friend_first: 4438 ticks (7.4 min at 10 Hz) against 5655 before (9.4 min): 1217 ticks (2.0 min) faster, below the 5400 floor of the pacing band, so that check fails. Seed 1 nest_first: 5518 (before 5492). Seed 42 nest_first: 4270 (before 6332). Seed 7 and seed 42 friend_first: the bot dies at the mound and never gets there. With the bite knob at x1.0 (wind-up 6) seed 1 friend_first ends at 5662 (before 5655).

