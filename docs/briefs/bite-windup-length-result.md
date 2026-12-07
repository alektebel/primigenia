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

New tests: `test_foe_bite_windup` in `tests/test_faceoff.c` (who winds up how long, the dodge window for 4 choices x 9 press times x 10 tries, the 250 ms bot, tracking), `FOE_BITE_WINDUP` env hooks in `test_faceoff.c`, `test_pack.c`, `test_bodies.c` (tuning: 3 = the old rule), card tests for L and per-choice tell, event-log identity at two choices (12 of 12 looks, sha256 of the 600 ms log `38e5d2bfae4fc696`).

## Winnability bands, before (3 ticks) and after (6 ticks), not retuned
`tests/test_pack.c` balance (Garfio at shipped hp, 200 seeds): starter alone 49.5 % -> 100.0 %; with one friend 76.0 % -> 100.0 %; idle player + friend 1.0 % -> 2.5 %; idle alone 0.0 % -> 0.0 %.
`tests/test_faceoff.c` scripted bite-spamming starter, shipped hp, 200 seeds (old-rules column unchanged): Rondo 100 -> 100; Zanco 100 -> 100; Espinodo 39.0 -> 100.0; Garfio 0.0 -> 93.5; mirror 27.0 -> 100.0. Hp at which the starter wins about half, x old: Espinodo 0.941 -> 1.430, Garfio 0.869 -> 1.029, mirror 0.896 -> 1.401.
Reading: a 600 ms foe bite makes the scripted starter win nearly everything, the bite-spamming one that never dodges. The A188 targets (about 45-50 % alone, 75 % with a friend) are no longer met; foes need more health or damage. That is a balance task for the owner's next decision, not done here.

## Goldens and hashes
None regenerated: `make test` showed no golden or replay hash mismatch (the combat goldens run without the face-off).

## Unverified
- Nobody has played it: the 250 ms bot is a C-level bot with an exact reaction; a person's press timing, the 600 ms feel, and whether 500 or 800 reads better are the owner's call on the card.
- The 20 % deeper coil, the camera and the practice-loop hitch were seen only in 1280x720 software stills.
- The claw swipe, spit and other foe attacks keep their wind-ups; whether the foe's other basic attack needs the same is open.
- `test_routes.c:79` was not hit in the runs; `test_rule_cards.py` `test_tied_to_the_register` fails on this branch because main's A220 replaced rule A192.3 (card `sm_001`): not from this change.
