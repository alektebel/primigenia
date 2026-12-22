# COLL-1 self-collision alpha fix: result

Branch `fix/self-collision-alpha` (= `tools/self-collision` + main). Tracker test COLL-1, decision A250.2. Brief: `docs/briefs/self-collision-alpha-fix.md`.
Owner page (Spanish): `build/parts-review/colisiones/index.html`, section "Arreglos" (build/ is not committed).

## Causes and changes

| fault class | cause | change (files) |
|---|---|---|
| `Invalid access of index '-1000'` at `action_body_map.gd` (every radial body: brujula, corona, cuarteta) | `creature_radial.gd` gives the disc and arm bones the ring `-1000` ("no spine ring"); the action map indexed `c.rad` with it and was left half built, so the action solver then raised thousands of follow-up errors (`Invalid access ... PackedFloat32Array`, ~600 000 log lines in one full run) | `action_body_map.gd` `_bone_radius`: disc = widest ring, arm bone = `arm_base_r`. Fault counts of the three radial bodies unchanged (brujula 34, others 0) |
| legs, neck and mouth under the ground in deaths and actions | the old `_ground_clear` only moved the joint next to the bone (max 0.5 rad, 2 passes), used a ball for the mouth, ran before the neck clamp (saturated limits undid it) and did not cover legs or the root | `action_solver.gd` (`_guard` rejects a strength `k` that sinks any bone or thigh girth; new `_ground_clear` lifts by pitching joints before the worst bone, nearest first; `_clamp_head` before and after), `action_body_map.gd` (`low_of`: lowest real point of a bone, `leg_rad`), `creature_reach.gd` (new: extreme points of the skin each bone carries alone and of the mouth part), `loco_rig_adapter.gd` (`_head_clear`: the same rule on the real skeleton, because the solver's rest skeleton does not know the loco head carriage; `_pose_bones` factored out) |
| knee and shin through the belly in turns, gallop, sprint | the two-bone IK has one free angle (the knee rotates about the hip-ankle axis) and nothing used it; swing feet crossed the midline and each other | `creature_leg_chain.gd`: `_lift_knee` (turns the knee about the hip-ankle axis until knee, shin and thigh girth clear the floor and the body capsule chain), `_ankle_out` (a swinging foot is sent back to its own side, clear of the legs of its side and of the body, level with the ground, inside the leg's reach), `thigh_radius`, `foot_length`, `body_clearance`; `creature.gd` `solve_legs` hands each leg the bone positions and ring radii; `loco_rig_adapter.gd` hands it `floor_y` and `swinging`. Planted feet are never moved (they would slide) |
| zanca legs 1-3 cm under the ground at rest (`godot-creature-test`: 114 failures) | `_make_leg` set the ankle height with the leg width BEFORE `part_proportions.leg_width` thickened the leg, so the sole (`width * .6` under the ankle) sat under the ground | `creature.gd` `_make_leg`: when the width rule makes a leg thicker the ankle goes up by the difference (thinner legs are left as they were: the gait scorecards were set with them). 114 -> 0 failures |
| part overlaps on the six | genome placement | `godot/game/data/merodeador.json` horn (t .87 -> .83, ang .4 -> .65), `rondo.json` ear (ang .7 -> .6); eyes untouched; `eye_position_guard.py --run`: ok (13 creatures, both switches); fixture hashes of `species:merodeador` and `species:rondo` updated in `tests/fixtures/bilateral_mesh_hashes.json` |

## Fault counts, before -> after (checker, all motions, mouth excluded from the work; full run `full`, 286 bodies, 4583 runs)

| body | ground | part-body | part-part | body-body | foot-float |
|---|---|---|---|---|---|
| espinodo | 39 -> 13 | 17 -> 4 | 90 -> 84 | 6 -> 6 | 0 -> 0 |
| garfio | 199 -> 34 | 414 -> 343 | 523 -> 493 | 119 -> 117 | 1 -> 0 |
| merodeador | 17 -> 4 | 69 -> 15 | 295 -> 182 | 2 -> 2 | 0 -> 0 |
| rondo | 157 -> 75 | 154 -> 62 | 448 -> 338 | 80 -> 67 | 0 -> 0 |
| rondo:bear | 195 -> 76 | 190 -> 85 | 448 -> 322 | 78 -> 74 | 0 -> 0 |
| e_first (starter) | 54 -> 21 | 79 -> 23 | 484 -> 453 | 0 -> 0 | 0 -> 0 |
| zanco | 3 -> 0 | 4 -> 2 | 5 -> 3 | 0 -> 0 | 0 -> 0 |
| zanco:horse | 3 -> 0 | 5 -> 2 | 34 -> 32 | 11 -> 11 | 0 -> 0 |

Mouth class is identical on every body (out of scope). Whole run: 71 360 baseline faults -> 60 173 (ground 5861 -> 2033, part-body 11286 -> 7029, part-part 16583 -> 14154, body-body 1831 -> 1639, foot-float 57 -> 41, mouth 35742 -> 35277).

Worst remaining per body (cm, motion, sample): espinodo ground 22.8 (charge, thigh), part-body 23.5 horn into body (charge); garfio ground 33.8 mouth (bite_walk_b), part-body 45.5 knee into the folded body in `run_turn_l` (not changed), body-body 14.6 spine skin pinch; merodeador ground 11.4 (charge, body), part-body 65.9 horn into body (bite_gallop, head bowed); rondo ground 14.1 (charge), part-body 30 `romo_0` (charge); e_first ground 4.5 (charge), part-body 2.9; zanco part-body 9.2 (death), part-part 3.5.

## Baseline (`tools/eval/collide-baseline.json`)
Lowered for the 264 bodies that improved; nothing raised. The gate (`make eval-collide`) still reports four bodies worse than the committed numbers:
- `review:garfio` 4068 -> 4661, `review:zanco:horse` 1146 -> 1480, `review:starters/a_grazer:horse` 1465 -> 1534: the committed baseline is older than the base commit (the base itself gives 4930, 1488 and 1547), so they were already over it before this work and this work lowers them. Their baseline values were not touched.
- `rand:5067` 11 -> 13 (base 11): a body-body skin pinch in `act:charge` (+1) and the body 9.8 cm under the ground in `act:charge` sample 48 (base 5.7 cm in one sample). NOT fixed: a real regression of 2 faults, left for the next pass (it comes with the root/neck lift on a body with a club mouth, `maza_2` 52 cm under the ground).

## Suites (exit codes, "checks, failures" lines in `build/logs/`)
godot-actions-test exit 0, 555 checks 0 failures; godot-test exit 0, M0 4824 checks 0 failures; godot-studio-test exit 0 (vertebra 12002, spine-v 187817, picking 100, budget 425, bar names 58, web validator 45: 0 failures); godot-play-test exit 0, 251 checks 0 failures; godot-first-quest-e2e exit 0, 27 checks, tick 7398 hash 842cb0e89089d1c4; eval-collide-controls exit 0 (10 bodies, 25 faults found, as expected).
godot-creature-test: test_creature 1598 checks 0 failures (was 114), realism 64 checks 0 failures, radial 286 checks 2 failures: `bilateral mesh unchanged: seed:Babosa` and `seed:Zancuda`. These two are still there (the older radial failures); the make exits 2 because of them. Not checked on a pristine checkout, but this change is a no-op at joints level 0, which the hash uses.

Movement eval (`tools/loco/loco_score.gd`, base commit vs this branch, `tools/loco/compare.py`): zoo scorecard bodies only (centipede, giant, hero, hexapod, longneck, mite, trotter); none of the six is in it. After the ankle sidestep was limited to swinging feet and the zanca offset to thickened legs: improved 34, regressed 24, unchanged 560; the regressions that remain are tiny (hero_steps limp 1.108 -> 1.159, mite limp +0.03, giant_climb knee-flip +0.001 and penetration 106 -> 111 cm p95, longneck_steps penetration 4.55 -> 4.68). An earlier version moved planted feet and slid them (centipede foot slip p95 0 -> 2.7 cm) and changed the zanca foot offset for every leg (hexapod limp 1.36 -> 2.13): both were corrected.

## What I looked at (software GL stills, before | after, same body, motion and sample)
garfio bite_far (head through the ground -> over it), starter death, espinodo charge, merodeador charge, rondo run (foot through the belly -> out), merodeador horn and eye, rondo ear and eye. Not fixed visually: garfio `run_turn_l` knee inside the folded body (identical before and after).

## For the owner to decide
- Garfio: horn `cuerno_8` into the body (10 cm) and crest `cresta_5` into the body (11 cm), horn against eye (4 cm). I tried moving horn t/ang and crest t: no small move clears them (the horn only clears the body at ang +0.4..0.55 and t -0.1, which swings the horn far from the original silhouette, and it then meets the fauces). Not applied.
- Merodeador horn into the body when the head bows in `bite_gallop` (66 cm) and Espinodo horn into the body in `charge` (23 cm): need the head/neck to bow less in those actions, or a shorter horn.
- Spine folds (garfio `spine_45` skin pinch 12-15 cm, gallop first-sample transients): idle/constant or one sample; not confirmed as visible in a render, left alone.

## Not verified
- Short clips (only stills). Leg-vs-leg crossing is reduced (rondo run foot|lower 7.2 -> 4.5 cm) but not gone.
- `make -o godot godot-creature-test` radial failures on a pristine checkout.
- Gallop first-sample transients (loco warm-up) and espinodo/rondo `charge` thigh and body under the ground (23 and 14 cm).

## Handoff
- Next: fix the `charge` root dip (rand:5067, rondo, espinodo), then horn/neck rules for the head-down actions, then Garfio's placement with the owner.
- Debug helpers I used live only in `build/tools/` (not committed). The checker runs: `build/eval-collide/{before6,full}`.
- Free ids unchanged (no event or snapshot added).
