# pointer-6b result (branch game/pointer-3, merged combat/pointer-6; tracker PF-3, decision A232.3)

GDScript only; `combat/pointer-6` merged locally (clean, no conflicts), extension rebuilt with `make godot`. No C change, nothing pushed, nothing in main.

## Launch lines (from the repo root)
- `godot --path godot -- --arena=pointer:2:2`  (2 foes, 2 friends already in the pack; `F` 1-3, `N` 0-2; `--arena=pointer:F` still means no friends)
- `godot --path godot -- --arena=pointer:raid`  (two scouts and a raider as one group, 2 friends); `--arena=pointer:raid:0` = the same with no friends
- `godot --path godot -- --pointer`  (the normal game)

## Done
1. **Friends in the arena.** Friends are the game's own pack members: the A174 nest family, i.e. the starter's own kind (same profile as the player), hatched bonded and in the pack at reset (`setup.family` + a HOME nest, `StageSetup.apply_pointer`). `StageSetup.parse_arena` reads the argument; `main.gd`, `game.gd`, `island.gd` carry `pointer_arena_friends` / `pointer_arena_raid`. With friends (or the raid) the foes get `group 1` and `setup.multi = 1` (as the first loop's raiders): without it the core fights one foe at a time and `friend_target` is always the active foe, so a click on another foe could not move the friends. Arenas without friends are unchanged. The raid uses the C raid profiles (scout, scout, raider; 45/45/81 hp), radius 0.42/0.42/0.6 m.
2. **Friend feedback** (`island/pointer_fx.gd`, `stage_ui.gd`, `island.gd`): a thin line (0.07 m, Palette.LICHEN) on the ground from each fighting friend to its `friend_target`, fading in/out in 0.15 s; the far end eases onto a new foe (exp, 95 % in 0.15 s) so a click on another foe swings the lines; a "z z" mark over a `resting` friend (its bar is already shown for wounded pack members and refills as the core heals it); a "!" over a friend under 25 % health, held 1.2 s so it can be read before the friend leaves the melee (the core backs off at the same 25 %); a friend's hit is a small lichen-coloured number (0.6x) beside the foe's own numbers, with the victim's flash and a light squash, and none of the player's feel (no hit-stop, trauma, kill slow motion, heavy cue). The player's feedback is unchanged.
3. The player's click orders them: nothing is sent (the core follows the kept target); shown by the lines swinging (tested against the real core: after LOCK + bite on foe 2 every fighting friend reports `friend_target` = foe 2).
4. **Opening vs biting: the rule working, not a bug.** The core (`pt_post`): `wedge` is set when a foe's melee wind-up starts with the player inside its reach and arc; an opening (event 42) needs that strike to END without landing and the player not to hit it that tick. A player who keeps biting stands still, so the strike lands (`landed` clears the wedge) and there is nothing to open. Measured on the real core, one Espinodo, 400 ticks, 3 seeds each:

   | play | strikes | began with the player in the wedge | landed on the player | openings |
   |---|---|---|---|---|
   | bite only (kept target, auto-bite) | 21 / 21 / 22 | 17 / 18 / 18 | 21 / 21 / 20 | 0 / 0 / 1 |
   | bite + dash sideways at the start of each wedge wind-up | 23 / 22 / 26 | 21 / 17 / 24 | 11 / 10 / 10 | 9 / 9 / 10 |
   | dash only, no bite | 14 / 12 / 13 | 12 / 10 / 11 | 3 / 3 / 4 | 8 / 9 / 8 |

   So openings come from leaving the wedge (dash, or a strike aimed where you no longer are), not from stopping the bite: the same bite order that "prevented" them while the player stood still opens the foe 9-10 times in 400 ticks when the player dashes out. The 4-5 strikes per run that began with the player outside the wedge never open (the wedge was never set): that is the "missed bite that did not open it". A light bite does not interrupt and its knockback (1.2 m) is not enough to turn a started strike into a miss in these runs (21 of 21 landed).
5. **Defeat still with a specific reason:** `docs/evidence/fight/pointer/12-defeat-raid-alone.jpg` (`--arena=pointer:raid:0`, bite-only: "Eran tres contra ti: haz aliados primero", kind `alone`, 3 foes). The player died in 95 ticks.
6. Suites: see below.
7. **Tests** (`pointer_fight_test.gd`, 4517 -> 4547 godot-test checks overall, +30): arena argument parsing, `pointer:2:2` (2 foes, 2 family friends in the pack, pointer on), `pointer:raid` (2 friends, two scouts and a raider), friend_target follows each click (2 foes, 2 friends, real core), `friend_view` fixtures (line, rest mark, "!", stale key), the fx node (line fades in, swings in 150 ms, "!" then "z z", gone on recovery). Scripted run `game/tests/pointer_raid_run.gd` (software GL, ticks not seconds, `friends=`, `play=dash|bite|idle`, `mode=run|rest`): 0 script errors in every run.

## Scripted raid run (`--arena=pointer:raid`, 2 friends, bite + dash out of wedges; the sim is frame-bound so runs differ with timing)
- Final unforced run: VICTORY at 87 ticks after the fight began; player 100 -> 76 hp; hits seen: player 4 (76 damage), friends 2 (33), foes 3; friend share 31 % of damage. Earlier runs of the same script: 76 % (5 friend hits, 72 dmg) and 0 % in one run where the friends were on foes but landed no hit that was counted. The share is therefore 0-76 % across runs, not a measurement; pointer-6's table (48 % for the raid with dashes, 20 seeds) is the number with statistics. Friends were on a foe line for 62-135 friend-ticks in every run.
- The outcome says VICTORY with 55 of 171 foe hp left in the last run (a foe not downed): not investigated.
- Without friends (bite only) the player died in 95 ticks.

## Evidence (`docs/evidence/fight/pointer/`)
`9-friends-target-lines.jpg` (friends with lines to their foes, bars), `10-friends-lines-after-force.jpg` (a second view of the lines), `11-friend-resting.jpg` (a friend resting: "z z", bar refilling; its hp was set to 20 by the debug op for this picture only, the run numbers are never forced), `12-defeat-raid-alone.jpg`.

## Unverified
- No still of the "!" mark (software-GL frames are slower than its 1.2 s hold; it is covered by the fx test), and no real-GPU, mouse or ear check (sounds unchanged).
- Line look (0.07 m, 70 % alpha) against the wedge and ring at the low camera; hit-number scale 0.6; hold time 1.2 s: all starting values for PF-3.
- Friends in the arena are family (the player's kind), not first-loop grazers; the pointer-6 table used Garfio friends.
- `foes` with friends use `multi` + `group`; `pointer:F` without friends keeps the old one-foe-at-a-time arena.

## Counts (every suite ran to completion on this branch after the merge)
- `make -k test`: exit 2, only the known `tests/test_routes.c:79` (routes_test); everything else passed ("98178 checks, 0 failed", faceoff 223595 checks, 973122 checks 0 failures in the world suite, 272 PASS lines).
- `godot-test` 4547 checks, 0 failures (4517 + 30). `godot-devtools-test` 4339/0. `godot-play-test` 251/0. `godot-first-quest-e2e` 27/0 (replay: same tick and hash).
- Six first-loop routes: 69 + 66 + 70 + 66 + 70 + 69 = 410 checks, 3 failures (seed 7 both orders, seed 42 nest_first: the known pacing failures), deaths=0 in all six.
- `python3 tools/loco/eval_gate.py --quick`: "GATE PASS: quick (442 cases compared); baseline baseline-f05a9d86; 79 s", nothing accepted, no protected file edited.
- `python3 tools/decisions/check.py check`: OK, 229 decisions, 790 rules, 0 stale citations.
- Not run: godot-actions-test, the soak.
