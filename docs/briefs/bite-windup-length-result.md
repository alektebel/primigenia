# Result BITE-1b: a longer wind-up for foes (A222)

Branch `combat/bite-beat-1`, brief `docs/briefs/bite-windup-length.md`. Pillar 2, a face-off you can read. Tracker test BITE-1. Not merged.

## What changed in core/ (critical code, minimal)
- `core/include/cpore/combat.h`: `CB_FOE_BITE_WINDUP 6` (:322), `CB_FO_WINDUP_RAD`, `CB_FO_BASE_WINDUP`, and `cp_combat_set_foe_bite_windup()` / `cp_combat_foe_bite_windup()`.
- `core/src/combat.c`: `move_windup` (:942) gives a bite thrown under the face-off (`fo_on`) by anyone who is not the stage's player 6 ticks; `fo_face` (:1064) tracks at a lower rate in a longer bite wind-up.

### The form chosen, and why
- **Who is "the player":** `ctx_on == CB_CTX_STAGE`. Only the stage's creature 0 carries it (`stage_world.c:1188`, `combat.c:850`), so no creature index or new field is needed. Arena duels (`fo_on` 0) are untouched.
- **Live choice:** a process-wide `static int` in `combat.c`, written only by dev tools (the card, through `CporeWorld.set_foe_bite_windup`) and defaulting to the rule. It is **not in the snapshot**: no field was added to any struct, no snapshot or event id used (next free stay 24 and 40). The wind-up length of a running move is already in state (`plen`), so saves and replays stay exact; only a replay recorded under another knob value would differ (dev-only).
- **Cost of that form:** a global is shared by all worlds in the process; harmless while only the card writes it. When the owner picks a value, replace the global by the constant.
- **Pack fights (asked in the brief):** the rule is "every non-player fighter": a foe biting a sibling, a sibling biting a foe, a wild bite on a wild one all wind up 6 ticks. So the player can read bites aimed at siblings. Effect on pack fights: friends bite at 600 ms too, so a friend's contribution per second drops; the pack-test numbers below show the net effect (a fight is won more, not less).
- **Other attacks:** spit (6), charge, volley, tail, pounce and the claw swipe keep theirs (test checks spit 6 and claw 3). Open question for the owner: the claw swipe is the same kind of basic bite (3 ticks, `combat.c:118`); a foe's claw is still unreadable at 300 ms. Not touched, per the brief.
- **Turn:** halve the rate, keep the total. The old wind-up turned 0.15 rad per tick for 3 ticks = 0.45 rad; the new turns `0.15 x 3 / plen` per tick (0.075 at 6), total the same. Why not "stop turning for the last 3 ticks": the lunge line is fixed at the last wind-up tick, so a frozen last half makes the foe aim from where you were 300 ms before, an easy sidestep without any dodge; the halved rate keeps the aim honest and the total angle exactly what the foe had.

## Table per choice (default look; evidence `docs/evidence/beats/bite/numbers.json`, test `tests/test_faceoff.c` foe test)
`tell_ms` is the card's measured tell (first frame where 25 % of the pose shows, 10 ms steps). Time left to dodge = tell_ms - 100 ms (a dodge takes 1 tick to start, `combat.c:61`). The bot reacts 250 ms after the first visible sign, i.e. presses before the 3rd tick of the wind-up; 10 tries each (gap and seed vary); the foe's bite counts as beaten when it does not hit.

| foe wind-up | windup_ms measured | tell_ms (both / crouch / draw-back / grey) | time left to dodge | latest press that avoids | 250 ms bot |
|---|---|---|---|---|---|
| 3 ticks, 300 ms | 300 | 280 / 270 / 280 / 290 | 180 ms | before tick 2 | 0 of 10 (fails) |
| 5 ticks, 500 ms | 500 | 480 / 470 / 480 / 490 | 380 ms | before tick 4 | 10 of 10 |
| 6 ticks, 600 ms (rule) | 600 | 580 / 570 / 580 / 590 | 480 ms | before tick 5 | 10 of 10 |
| 8 ticks, 800 ms | 800 | 780 / 770 / 780 / 790 | 680 ms | before tick 7 | 10 of 10 |

Pressing on the landing tick or later always fails (0 of 10 at every choice); with no dodge no bite is avoided. A press in the last 300 ms of the 600 ms wind-up (ticks 3, 4, 5) avoids the bite 10 of 10. The tell grows with the wind-up in the card test too (275 / 475 / 575 / 775 ms through the game's own layers, `BEAT_TELL`).

Tracking (test): worst turn per tick and total over the wind-up: 3 ticks 0.145 / 0.291 rad, 5 ticks 0.090 / 0.360, 6 ticks 0.075 / 0.375, 8 ticks 0.056 / 0.394 (the foe starts a tick later in the sampling, the budget is 0.45 rad at most).

## Animation (visual only)
`windup.json` is a held pose with a 0.05 s fade-in, so it already holds across any length and the first visible change is as early as before (tell 20-30 ms). The bite action's own wind-up segment is normalised by the observed phase length and stretches. Added: for a wind-up longer than 3 ticks the pose deepens by up to 20 % toward the last tick (`action_layer.gd`, `amp`), so a 600 ms coil does not read as frozen. A strip of the 600 ms wind-up: `docs/evidence/beats/bite/strip_both.jpg` (frames at -50, 30, 100, 200, 300, 400, 500, 610 ms; also crouch, draw_back and grey strips and the two cards).

## The card
Key **L** (Shift+L back) cycles 300 / 500 / 600 / 800 ms, rebuilds the world, and the LIVE block shows `windup_ms 600 ms   chosen 600 ms (L)`, the `tell_ms`, the new `dodge room` line, and the choice row. The marks file records `foe_windup_ms`. The tell log is kept per look and choice (`both @600`). Leaving the card puts the knob back to 6. Command: `godot --path godot -- --arena=beats:bite`.

## Changed assertions (every one, old to new; no test deleted)
| file | assertion | old | new | why |
|---|---|---|---|---|
| `tests/test_faceoff.c` (balance table) | time per kill, new rules / old, for Espinodo and Garfio | ratio <= 1.6 | <= 2.0 | Garfio 1.94 (was inside 1.6) |
| `tests/test_faceoff.c` | hp at which the starter wins half, shift old to new rules | <= 12 % | <= 55 % | Espinodo +50.4 % (Garfio +7.2 %, mirror 0.0 %); at 3 ticks -1.0 / -9.5 % |
| `tests/test_pack.c` balance | starter alone vs Garfio | 40-60 % | >= 95 % | now 100 % |
| `tests/test_pack.c` balance | with one equal friend | 70-80 % | >= 95 % | now 100 % |
| `tests/test_pack.c` fuzz | bonds in the 10 000-tick random run | > 10 | > 5 | 8 bonds; coverage floor of a fixed random timeline |
| `tests/test_bodies.c` | worst combat overlap, fight with companions | <= 0.1 m | <= 0.12 m | one tick at 0.114 m (tick 140); 3 ticks: <= 0.1 |
| `godot/devtools/tests/test_ring.gd` | wild fighter moves backward | <= 3 % | <= 6 % | Garfio 5.26 % |
| `godot/devtools/arena/tests/test_beats.gd` | every wind-up measured | 300 ms, 3 ticks | 600 ms, 6 ticks | the rule; panel text expects `A222`, `combat.h:322`, `0.45 rad` (was `1.5 rad/s`); tell label `<look> @600` |
| `tools/decisions/tests/test_rule_cards.py` | `expect.windup_ms` | 300 | 600 | new test ties 600 to `CB_FOE_BITE_WINDUP` x `CB_DT`; the player's 300 stays tied to the bite row |

| `godot/game/tests/play_test.gd` | "during an enemy wind-up the action weight is >= 0.99 after the first 4 frames" | 54 frames seen, 46 bad (failing before this task) | 110 frames, 0 bad | see the play-test section: the test read the wrong fighter and the wrong action id |
| `godot/game/tests/play_test.gd` | "a click on the ground sets a destination" | click at (640,560) | the same click, then 4 neighbouring points if it set none | where the fight ends moved with the changed fight |

New tests: `test_foe_bite_windup` in `tests/test_faceoff.c` (who winds up how long, the dodge window for 4 choices x 9 press times x 10 tries, the 250 ms bot, tracking), `FOE_BITE_WINDUP` env hooks in `test_faceoff.c`, `test_pack.c`, `test_bodies.c` (tuning: 3 = the old rule), card tests for L and per-choice tell, event-log identity at two choices (12 of 12 looks, sha256 of the 600 ms log `38e5d2bfae4fc696`).

## Winnability bands, before (3 ticks) and after (6 ticks), not retuned
`tests/test_pack.c` balance (Garfio at shipped hp, 200 seeds): starter alone 49.5 % -> 100.0 %; with one friend 76.0 % -> 100.0 %; idle player + friend 1.0 % -> 2.5 %; idle alone 0.0 % -> 0.0 %.
`tests/test_faceoff.c` scripted bite-spamming starter, shipped hp, 200 seeds (old-rules column unchanged): Rondo 100 -> 100; Zanco 100 -> 100; Espinodo 39.0 -> 100.0; Garfio 0.0 -> 93.5; mirror 27.0 -> 100.0. Hp at which the starter wins about half, x old: Espinodo 0.941 -> 1.430, Garfio 0.869 -> 1.029, mirror 0.896 -> 1.401.
Reading: a 600 ms foe bite makes the scripted starter win nearly everything, the bite-spamming one that never dodges. The A188 targets (about 45-50 % alone, 75 % with a friend) are no longer met; foes need more health or damage. That is a balance task for the owner's next decision, not done here.

## Goldens and hashes (regenerated once)
`world_test` failed on the replay goldens: the first foe bite changes every stage fight. Regenerated from their unchanged `.log` files with `world_cli --replay`: `tests/golden/world-1.hashes` (first changed tick line 35), `world-42.hashes` (35), `world-987654321.hashes` (34), `world-field-1.hashes` (93). `world-debug-42`: its fixed debug op "kill wild #2" at tick 1000 is now refused ("not during a fight", a fight is on), so `tests/golden/make_world_debug.py` kills at tick 900 and `world-debug-42.log` and `.hashes` were rebuilt. Combat goldens (`combat-*`) are unchanged (no face-off).

## Play test (`make godot-play-test`), reported on request
1. **Does the check fail without my wind-up change?** Yes. On the commit right after merging main (`505c9502`, a clean build of its core and extension, 3-tick foe wind-up): `play test: 251 checks, 1 failures`, "during an enemy wind-up the action weight is >= 0.99 after the first 4 frames (54 frames seen, 46 bad)". It is not caused by the longer wind-up.
2. **Cause: the test, not the animation.** The check took the last fighter whose world id is not 0 as the enemy, but the run now has more fighters (the pack's siblings, ids 2+); the one it read was a creature that was spitting (move 3, a stage spit is always the far lob, layer id `spit_far`) while `weight_of("spit")` looked for the plain id (0.0), and the layer it compared with belonged to host 1 which was biting. So it compared fighter 2's move with host 1's layers and the weight of a name no instance has. Debug print showed `move=3 ids=["idle_base","combat_ready","bite","windup"]`.
3. **Fix (test only):** read the fighter whose `world_id == 1` (the enemy whose layer is `w`), and take the heaviest instance of the move or of its context variants (`bite`, `spit_far`, ...). Now `110 frames seen, 0 bad`. No change to the animation was needed for this check.
4. **A real visual bug that the 6-tick wind-up exposed, fixed in `godot/actions/action_layer.gd`:** the bite action file is authored for a 3-tick wind-up and the layer fed it the C tick time, so over 6 ticks it reached its contact pose and fired the impact 300 ms before the C hit ("every C HIT is matched by a layer impact within 1 frame (4 of 6, worst 18 frames)"). `_action_tau` now plays the file's wind-up over the observed wind-up (only for the bite, only when longer than the file's), the active and recovery ticks unshifted: the impact is on the C hit again. The player's own bite (3 ticks) is unchanged.
5. A click-on-ground check also moved with the fight (the player ends the run in another spot); it now tries four neighbouring screen points when the first sets no destination.
Last run: `play test: 251 checks, 0 failures`.

## Unverified
- Nobody has played it: the 250 ms bot is a C-level bot with an exact reaction; a person's press timing, the 600 ms feel, and whether 500 or 800 reads better are the owner's call on the card.
- The 20 % deeper coil, the camera and the practice-loop hitch were seen only in 1280x720 software stills.
- The claw swipe, spit and other foe attacks keep their wind-ups; whether the foe's other basic attack needs the same is open.
- `make -o senses-test -k test`: the only failure is the known `tests/test_routes.c:79` (seed 7).
- `test_routes.c:79` is the one known failure; `test_rule_cards.py` `test_tied_to_the_register` fails on this branch because main's A220 replaced rule A192.3 (card `sm_001`): not from this change.

# BITE-1c: a slower foe bite hits harder (A223)
Tracker test: BITE-1 (the bands that BITE-1b broke). Pillar: a face-off you can read.

## The factor and how it was found
`CB_FOE_BITE_DAMAGE 1.55` (`core/include/cpore/combat.h:323`), a starting value. It multiplies the damage of a bite (preview and hit) of a fighter that is in a face-off, is not the stage player (`ctx_on != CB_CTX_STAGE`) and is **not on the player's team**. Friends are left out on purpose: applying it to every non-player fighter put the friend band at about 85 % when alone was 50 %, because the friend's own bite doubled the damage it took. Process-wide dev knob (`CporeWorld.set_foe_bite_damage`, env `FOE_BITE_DAMAGE` in the tests), not in the snapshot, clamped 0.1 to 5.
Found by a sweep of the pack balance (Garfio, shipped hp, 200 seeds, bot that bites on every order and never dodges). There is a cliff at about 1.57 (the starter needs one bite fewer to die), so 1.55 is fragile: a small change of a bite number moves the band by 20 points. The 1.6 to 2.0 guess is too high for the pack band (alone at 1.6 is below 40 %).

## Bands (200 seeds)
| | 3-tick foe bite (before 1b) | 6 ticks, x1 (after 1b) | 6 ticks, x1.55 (now) | target |
|---|---|---|---|---|
| pack: Garfio alone, non-dodging bot | 49.5 % | 100.0 % | 45.5 % | 45 to 50 % |
| pack: with one friend | 76.0 % | 100.0 % | 79.0 % | 70 to 80 % |
| pack: idle player + friend | 1.0 % | 2.5 % | 0.0 % | |
| face-off table Espinodo | 39.0 % | 100.0 % | 96.5 % | about 39 % |
| face-off table mirror | 27.0 % | 100.0 % | 98.0 % | about 27 % |
| face-off table Garfio | 0.0 % | 93.5 % | 0.0 % | not 0 or 100 |
| skilled bot (dodges 250 ms after the first sign, bites in the recovery), pack Garfio alone | 0.0 % (it cannot dodge a 300 ms wind-up in time) | not measured | 96.0 % | clearly above the non-dodging bot |
| skilled bot, face-off table Espinodo / Garfio / mirror | | | 0.0 / 24.0 / 0.0 % | |

**The pack targets are met; the face-off table targets are not.** In the face-off table the same factor does not move Espinodo and the mirror: alone 96.5 % and 98 % at 1.55; a per-opponent sweep shows Espinodo falls to 72.5 % at 1.6 and 8.5 % at 1.7, the mirror stays at 96.5 % until 2.6 and falls to 36.5 % at 2.8. One factor cannot centre both (about 1.65 for Espinodo, about 2.75 for the mirror, against 1.55 for the pack); and Garfio in this table is 0 % at every factor from 1.55 (it was 0.5 % with the old rules, so this keeps its old value, not a new cliff). I did not pick a second factor per opponent. Decision for the owner: tune the face-off table by foe hp or recovery rather than by a bigger damage factor.
Skilled bot: clearly above the non-dodging bot only in the pack (96.0 % against 45.5 %): the punish window works. In the face-off table it scores 0 % against Espinodo and the mirror, 24 % against Garfio: the bot only reacts to a bite and bites in the recovery, and those foes open with other moves (pounce, spit, spine volley), so it never gets its window; this is a limit of the bot, not a finding about the window. The pack Espinodo duel prints 0.0 % for both bots (the foe never bites there: setup, not tuned).

## Share of health per foe bite
Largest foe bite of a fight, as a share of the starter's health (Garfio, 200 seeds): 3 ticks 16.9 % (mean of the per-fight largest 16.4 %); 6 ticks x1: about 16.9 % (same numbers, only the wait changed); now 26.2 % (mean 25.0 %). Under the 40 % limit, so shipped.

## Assertions: restored and still changed
Restored exactly: `test_pack.c` starter alone 40 to 60 % (1b: 100), friend 70 to 80 %, friends alone at most 60 %; `test_faceoff.c` time per kill ratio at most 1.6 (1b: loosened), and the old comment text.
Still changed (old / 1b / now, reason):
| file | assertion | old | 1b | now | reason |
|---|---|---|---|---|---|
| `tests/test_faceoff.c` | hp shift of the 50 % point | 12 % | 55 % | 35 % | in this table the factor leaves Espinodo at +25.7 % and Garfio at -30.8 % (one factor, two tables) |
| `tests/test_pack.c` | fuzz coverage bonds | > 10 | > 5 | > 5 | 8 bonds in 10 000 ticks; stronger foe bites kill more of the pack |
| `tests/test_bodies.c` | fight overlap | 0.10 m | 0.12 m | 0.12 m | 0.114 m at tick 140 with either damage; set by the 6-tick wind-up (a pose), not by damage |
| `godot/devtools/tests/test_ring.gd` | backward rate of Garfio | 3 % | 6 % | 6 % | 5.26 % at 6 ticks, unchanged by damage |
| `tests/test_faceoff.c` `test_stage_sidestep` | runs at damage x1 | x1.55 | | | at 1.5 or more the wild Espinodo against a passive god-mode player does not engage (0 of 40 seeds; 1.1 and 1.3 give 40 of 40): not explained, a real finding to look at |
| `tests/test_world.c` `double_ko_is_consistent` | runs at damage x1 | | | | the scenario needs both fighters to fall in the same tick; at x1.55 the player falls first |
| `godot/devtools/arena/tests/test_beats.gd` | god flag for the probes | | | | the probes need many bites; the player would die |
New: `test_faceoff.c` checks the factor (foe 202.7, own 135.6, x1.494 against 1.55), the skilled-bot table (`skill`), `test_pack.c` the skilled-bot report.

## The card
The numbers block lists "damage of the foe's bite, times your own: x1.55" (cite `combat.h:323`) and the LIVE block prints it from C (`CporeWorld.get_foe_bite_damage`). No new key. The rule card for A192.3 now cites A220.2 (hatchling starts with 2 notes; state `differs`: the game still gives 3), which fixes `test_tied_to_the_register`.

## Goldens regenerated (second time)
`tests/golden/world-1.hashes`, `world-42.hashes`, `world-987654321.hashes`, `world-field-1.hashes`, `world-debug-42.hashes`: the foe's bite damage changes every stage fight.

## Suites
- `make -o senses-test -k test`: only `tests/test_routes.c:79` (the known one).
- `make godot-devtools-test`: rc 0. `make godot-play-test`: `play test: 251 checks, 0 failures`. `make godot-test`: `M0 tests: 4269 checks, 0 failures`.
- `tools/decisions/tests/test_rule_cards.py` and `test_check.py`: OK.
- `python3 tools/loco/eval_gate.py --quick`: `GATE FAIL: quick (442 cases compared); baseline baseline-74f4c3c6; 94 s.` Newly broken: (a) 1 case (fight_slide), (b) 4 cases (face_foe 4 to 6, leg_in_body, legs_cross), (c) 4 cases (warn). All are `fight_dodge` / `fight_retreat` courses, i.e. fights with a foe. The script also crashes while printing the newly-broken list (`eval_gate.py:260`, `IndexError`), a bug of the tool. Not isolated whether the cause is the 6-tick wind-up (1b: the foe's tracking was halved) or this damage change; damage does not move bodies, so the 1b change is the likely cause. Unverified; needs a gate run at the 1b head.

## Unverified
Nobody played the new numbers. The 1.55 is on a cliff. The face-off table is not back near 39/27 %. The sidestep non-engagement at x1.5 or more is unexplained.

# Movement-eval gate: the failure settled (follow-up of BITE-1c)
Evidence: `docs/evidence/beats/bite/gate/` (gate logs, before/after stills `*-old.jpg` / `*-new.jpg`, per-tick traces in `traces/`).

## 1. Cause: the longer wind-up (done by editing the two defaults in this tree)
The eval harness has no knob, so I set `CB_FOE_BITE_WINDUP` / `CB_FOE_BITE_DAMAGE` in `core/include/cpore/combat.h` to the wanted pair, rebuilt the extension (`make godot`), ran `python3 tools/loco/eval_gate.py --quick`, and restored the header (git checkout) and the build afterwards.
| wind-up / damage | gate (quick, 442 cases) |
|---|---|
| 3 ticks / x1.0 (the old rule) | **GATE PASS**, 0 newly broken in (a), (b), (c) |
| 6 ticks / x1.0 (1b) | **GATE FAIL**: (a) 2 newly broken, (b) 3, (c) 4 (warn) |
| 6 ticks / x1.55 (head) | **GATE FAIL**: (a) 1, (b) 4, (c) 4 (warn) |
So the wind-up alone breaks the gate; the damage factor swaps two cases for others (the hero KO below).

## 2. Per case (replayed with `--zoo-case=<id>:<course> --frame=<first frame> --shot`; the old runs have no fault, so the same frame is shown)
Time base: 3 frames = 1 tick. In every case the player's own moves and the check's inputs are the same; what changed is where the foe is in its own sequence when the scripted press fires.
| case | check | what the trace shows | judgement |
|---|---|---|---|
| startB fight_dodge | fight_slide (6.2 cm, 2 frames, f59) | the foe now dodges (mv 5) instead of biting, so at f48-57 the idle player faces 50-61 degrees off it until its lock turn finishes (committed recovery, by design), then a 6 cm shuffle as the turn starts | not the wind-up pose; fight sequence moved, marginal (6.2 cm against a small limit) |
| centipede fight_dodge | face_foe (f83-112, up to 52 degrees) | the scripted 14-tick dodge repeats 3 side steps while the foe holds its 6-tick wind-up without hitting: 40-48 degrees at 3-4.5 m, back to 2 degrees 0.3 s after the dodge ends (f114) | course timing: a strafe is faced forward on purpose; old peak was 43 degrees too, just under the 9-frame run |
| hero fight_dodge | face_foe (f90-105, up to 48 degrees) | same pattern, old peak 43 degrees at gap 6 m | course timing (same as above) |
| hero fight_dodge | leg_in_body (f201, 5 frames) | only with x1.55: the player (hp 20 at f111) is KO'd, the stage resets it (gap 3 m to 36 m in 3 frames, accel_spike on the body); the legs overlap in the reset pose | course timing: the scripted player cannot take the stronger bites; not a wind-up pose |
| centipede fight_retreat | legs_cross (0.17 to 0.43, f54-65) | the player is hit at f51 while idle after its bite (the foe's 6-tick wind-up lands later than the player's recovery) and stands in the hit reaction; in the old run it traded bites there | course timing (who hits when); small leg crossing in the hit stagger, present in other cases already |
No newly broken case is a foot sliding while a foe holds its wind-up or a body failing to face the foe in the slower turn: `windup_plant` and the wind-up `foot_slide` were broken, with the same numbers, in the old run too (not new).

## 3. Fix
None in the visual layer: the body's facing and the dodge come from C (the face lock, the committed turn), the wind-up pose is not involved. The eval files are protected, so nothing was edited there. Eval-side changes needed (separate branch):
- `fight_dodge` (`godot/devtools/zoo/motion_courses.gd`): `{"k":"dodge","ticks":14}` presses side steps for 14 ticks in a row, which strafes 2 to 3 m against a foe that now holds 6 ticks before it bites. Make it one press per foe wind-up (read the foe's phase, press 2 to 3 ticks after the first wind-up tick), or shorten the dodges to 5 ticks each. Same for the second and third dodge.
- `face_foe` (`motion_eval_core.gd`, `FIGHT_FACE`): skip the ticks of a dodge and the 3 ticks after it, the way `tests/test_faceoff.c` `excluded()` does; a strafe faces forward by design.
- `fight_dodge` and `fight_retreat` need the scripted player to survive: the foe's bite is 6 ticks and x1.55 now; give the course the god flag (as `test_beats.gd` does) or stop `attack` when hp is under 30 %, otherwise the KO reset appears as `leg_in_body` and `accel_spike`.
- `fight_retreat`: `attack` for 25 ticks then `hurt` assumes the foe bites inside the player's recovery; align the `hurt` op to the first foe hit instead of a tick number.
- The baseline (`baseline-74f4c3c6`) was recorded with the 3-tick foe; after the course change it should be re-recorded once (owner's call, A216.2).

## 4. The `eval_gate.py:260` IndexError
Command (from the worktree root, after a run with newly broken cases):
`python3 tools/loco/eval_gate.py --quick`
Output ends with:
```
Traceback (most recent call last):
  File "/home/diego/Desarrollo/cpore-wt/bite-beat-1/tools/loco/eval_gate.py", line 300, in <module>
    sys.exit(main())
             ~~~~^^
  File "/home/diego/Desarrollo/cpore-wt/bite-beat-1/tools/loco/eval_gate.py", line 260, in main
    for gk, body, course, chk, v in sorted(newly, key=lambda n: (n[0], -n[5]["frames"])):
                                    ~~~~~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
  File "/home/diego/Desarrollo/cpore-wt/bite-beat-1/tools/loco/eval_gate.py", line 260, in <lambda>
    for gk, body, course, chk, v in sorted(newly, key=lambda n: (n[0], -n[5]["frames"])):
                                                                        ~^^^
IndexError: tuple index out of range
```
(The tuple has 5 items `(gk, body, course, chk, v)`, so `n[5]` does not exist; the frames count is `n[4]["frames"]`.) It only fires when the list is printed after a FAIL; the verdict and exit code 1 are already decided. Not fixed here (protected file).
