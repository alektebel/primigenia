# ALPHA-1 result: the pointer fight on in the prologue, checked by bots (T7)

Branch `game/alpha-fight`. Pillar: core loop playable. Decisions A232, A238, A240. Nothing was played with a real mouse, GPU or ears.

## What changed
1. **Switch.** `Game.POINTER_DEFAULT := true` (`godot/game/game.gd`); `Game.pointer_mode` starts from it. **To go back to the duel for everyone: set that constant to `false` (one line).** For one launch: `-- --duel` (`main.gd`; the run still goes through the menu). The stage's C default stays off; island.gd still calls `StageSetup.apply_pointer` only when `Game.pointer_mode`. Saved scenarios/saves carry their own C flag (a loaded game keeps the mode it was saved with; inferred from the unchanged e2e hash, not tested on a real save).
2. **Scripted players.** `first_quest_e2e.gd`: `_pbite` (click foe = LOCK + repeating ATTACK through `PointerFight.left_release`), `_dash_out` (DASH sideways out of a wedge), the Garfio `duel` variant walks to 12 m then clicks the foe. `first_loop_e2e.gd` (extends it): the raid scout click and `_pointer_fight` (keep target, dash out of wedges, flee under 25 hp). Variant args `faceoff` (both scripts) keep the duel path proven. `play_test.gd` pins `pointer_mode = false`: it is the duel's UI suite.
3. **Bots in C** (`tests/test_pointer.c`, `bots_table`; `make pointer-test`): careful = `pscript` with dashes, masher = keeps the target and bites, runner = bites then heads away for 15 s (runner = after 6 s, runner2s = after 2 s). 20 seeds, real 100 hp starter, flat terrain. Scout = one raider scout (45 hp); raid = two scouts and a raider; friends = bonded Garfio.
4. **Tuning** (one round, pointer only): new `CB_PT_BITE_K` in `combat.h`, the pointer player's bite and dash damage factor, 1.0 -> 0.85 (applied at the hit-damage line in `combat.c` for `pt_on` attackers only; the duel never sees it). Foe hp lives in the raider profile the duel shares, so the player's side was the only pointer-only lever.
5. **world.h:508** now cites A238.1, A232.2; `check.py check` OK.

## Bot table (win % / mean seconds of a won fight / mean hp left in wins). Before = `CB_PT_BITE_K` 1.0, After = 0.85
| bot | foes | friends | before | after | target |
|---|---|---|---|---|---|
| careful | scout | 0 | 100 / 6.1 s / 47 | 95 / 6.5 s / 47 | >= 85 ok; time 8-25 s: **missed** |
| masher | scout | 0 | 100 / 3.5 s / 47 | 80 / 4.0 s / 47 | >= 60 ok; time **missed** |
| runner (6 s) | scout | 0 | 100 | 80 (runner2s: 100) | >= 80 ok |
| careful | raid | 0 | 70 / 9.9 s / 40 | 45 / 11.4 s / 32 | <= 50 ok (was missed) |
| masher | raid | 0 | 35 | 20 | (no target) |
| runner (6 s) | raid | 0 | 40 | 35 (runner2s: 100) | >= 80: **missed for the 6 s runner**, met when it leaves after 2 s |
| careful | raid | 1 | 95 / 7.3 s / 77 | 100 / 7.7 s / 81 | (no target) |
| masher | raid | 1 | 60 | 55 | (no target) |
| careful | raid | 2 | 100 / 6.6 s / 76 | 90 / 6.8 s / 79 | >= 75 ok |
| masher | raid | 2 | 80 / 4.7 s / 47 | 75 / 5.4 s / 47 | >= 40 ok |

Other values tried (all in this round, scout careful / masher / raid-alone careful): 0.9 = 100 / 100 / 50; 0.75 = 75 / 30 / 45; 0.65 = 75 / 30 / 40; 0.5 = 75 / 5 / 35. The scout fight is a cliff: the scout kills the starter in two hits ("hp left 47" in every win = the starter took one hit), so the scout targets and the raid-alone target cannot both be met with the player's damage; 0.85 is the value that meets the win targets and the raid-alone one. **Missed and left as is:** a won scout fight lasts 4-6.5 s, not 8-25 s (more time needs foe hp or scout damage, which the duel shares: not touched, the owner's play decides); the 6 s runner against the raid (it dies in the six seconds it fights; a runner that leaves after 2 s escapes 100 %).
Not asserted: the table prints, the run only requires the suite to pass.

## Pacing, six routes with the pointer fight on (`first_loop_e2e.gd`, `CB_PT_BITE_K` 0.85; ticks)
| route | raid | fight | egg | friend | recruit | nest | evolve | deaths | failed checks |
|---|---|---|---|---|---|---|---|---|---|
| seed 1 friend_first | 880 | 1048 | 1106 | 2092 | 4100 | 3478 | 4521 | 0 | two grazers share the pack; evolution pacing (4521 < 5400); quest records evolution with owned spines |
| seed 1 nest_first | 880 | 1048 | 1106 | 3799 | 4578 | 2503 | 5914 | 0 | first friend in pack (3799 > 3600) |
| seed 7 friend_first | 883 | 1053 | 1105 | 2094 | -1 | -1 | -1 | 0 | 7: the mound is never bitten (the bot spends the run in the raider-nest fight and flees) |
| seed 7 nest_first | 883 | 1053 | 1105 | 4473 | 5249 | 3180 | 5649 | 0 | friend 4473 > 3600; recruit 5249 > 4800 |
| seed 42 friend_first | 759 | 917 | 972 | 1943 | 4342 | 3376 | 5422 | 0 | two grazers share the pack; quest records evolution with owned spines |
| seed 42 nest_first | 759 | 917 | 946 | 9009 | 9764 | -1 | -1 | 0 | 12: the mound is never bitten (as seed 7 friend_first); also ran past the wall-clock guard on the first run at `timescale` 4 |
Before (duel): seed 7 both and seed 42 nest_first failed pacing; seed 1 passed. Now seed 1 both fail too and the two nest fights above do not finish. The raid itself is fine (raid and first fight ticks inside the bands, egg returned). **What breaks is the route bot in the raider-nest fight (3 to 8 foes), not necessarily the game**: it keeps one target, never retreats to friends and flees at 25 hp, then re-engages. Inferred, not checked: that a human playing the pointer fight would clear that fight. Bands not edited. **Proposed bands only after the owner plays it**: the friend and recruit bands (1800-3600, 3000-4800) move late by 400-1000 ticks in the nest_first routes; evolution 5400-7200 moves to about 4500-6000 for friend_first (4521, 5422). I would not re-band the nest break until a pointer bot or the owner clears the mound.
The route run re-saves `godot/scenarios/creature/after_first_loop.*`; it was reverted (one mistaken commit, restored in the next).

## Suites
- `make -k test`: only `tests/test_routes.c:79` fails (as allowed); `make pointer-test` passes with the bot table (`bots_table`).
- `make godot-test`: 4564 checks, 0 failures. `make godot-play-test`: 251 checks, 0 failures (with `pointer_mode = false` pinned; 246 checks / 7 failures with the pointer fight on).
- `make godot-first-quest-e2e`: 27 checks, 0 failures, replay ends at the same tick and hash; with `E2E_ARGS=faceoff` the same 27 / 0. The Garfio `duel` variant: pointer mode wins seed 1 (hp 100 -> 34), `faceoff duel` wins (hp 100 -> 53).
- `python3 tools/loco/eval_gate.py --quick`: gate passes (no zoo file touched). `python3 tools/decisions/check.py check`: OK.
- Not run: `make godot-devtools-test`, the `-- --duel` launch flag on a real window (read, one line), `make godot-first-loop-e2e` as a pass/fail gate (it fails on the pacing above).

## Existing assertions changed
None edited. `play_test.gd` now sets `game.pointer_mode = false` (the duel's petals and wind-up tell checks fail with the default on: 7 failures seen with it on). First-quest e2e got the `faceoff` variant instead of a changed check.

## Unverified
- No real mouse or GPU play; whether 0.85 feels right is the owner's call (PF-2).
- The bots' dash is the test bot's (it reads `pt.wedge` from the core); a human reads the foe's tint.
- Seed 7 friend_first, seed 42 nest_first: why the bot never gets to bite the mound is read from traces (the bot at hp 9-23 in a 3-8 foe fight), not fixed.
- The e2e `Further` chain has no fights, so its hash is the same with the pointer fight on or off; only the Garfio `duel` variant fights.
