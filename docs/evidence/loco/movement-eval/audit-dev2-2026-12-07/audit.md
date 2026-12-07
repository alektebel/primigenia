# movement-eval false-alarm audit: dev2

30 flagged (case, check) pairs sampled at random (seed in sample.json), spread over the checks, one picture each: the frame of the check's first fault with the overlay (foot state, target, home, support polygon, the faulting limb marked). A verdict is what the picture shows at the marked limb: `real` (a visible fault), `false` (nothing visibly wrong), `unclear` (cannot tell from one frame).

| check | sampled | real | false | unclear | false-alarm rate |
|---|---|---|---|---|---|
| face_foe | 2 | 0 | 2 | 0 | 100 % (2 of 2 decided) |
| fight_slide | 1 | 0 | 0 | 1 | - |
| windup_plant | 1 | 0 | 0 | 1 | - |
| foot_under | 2 | 2 | 0 | 0 | 0 % (0 of 2 decided) |
| foot_float | 2 | 0 | 1 | 1 | 100 % (1 of 1 decided) |
| foot_slide | 2 | 0 | 0 | 2 | - |
| knee_flip | 2 | 2 | 0 | 0 | 0 % (0 of 2 decided) |
| overstretch | 2 | 0 | 0 | 2 | - |
| legs_cross | 2 | 0 | 1 | 1 | 100 % (1 of 1 decided) |
| leg_in_body | 2 | 1 | 0 | 1 | 0 % (0 of 1 decided) |
| body_in_terrain | 2 | 2 | 0 | 0 | 0 % (0 of 2 decided) |
| accel_spike | 2 | 0 | 0 | 2 | - |
| far_from_core | 2 | 0 | 0 | 2 | - |
| hover | 2 | 2 | 0 | 0 | 0 % (0 of 2 decided) |
| dig_still | 2 | 0 | 0 | 2 | - |
| dig_no_reach | 2 | 2 | 0 | 0 | 0 % (0 of 2 decided) |
| all | 15 | 11 | 4 | | 27 % |

Small samples (2 to 4 per check): the rates are indications, not measurements.

## Cases

| # | body | course | check | first frame | worst | leg | verdict | note | replay |
|---|---|---|---|---|---|---|---|---|---|
| 01 | bank:20356235 | fight_flee | accel_spike | 21 | 875.594 | body | unclear | a spike is an event in time; one frame cannot show it. The run also shows a stalled flag: the flee course ran into the edge of the field (course bug, fixed) | `godot --path godot -- --zoo-case=bank-20356235:fight_flee --fault=accel_spike` |
| 02 | bank:20522534 | turn180_sprint | body_in_terrain | 0 | 0.051 | body | real | feet markers 15-36 cm under the ground, body in the turf at the sprint start | `godot --path godot -- --zoo-case=bank-20522534:turn180_sprint --fault=body_in_terrain` |
| 03 | canon:tragarenas | dig | dig_no_reach | 15 | 0.568 | body | real | legless body floats about its own thickness over the ground, the head never comes down to dig | `godot --path godot -- --zoo-case=canon-tragarenas:dig --fault=dig_no_reach` |
| 04 | bank:20672995 | dig | dig_still | 15 | 0.014 | body | unclear | the check measures the whole dig window; the first frame of it shows nothing yet | `godot --path godot -- --zoo-case=bank-20672995:dig --fault=dig_still` |
| 05 | bank:20427506 | befriend_approach | face_foe | 348 | 48.372 | body | false | 40.2 degrees against a 40 degree limit: visibly facing the foe | `godot --path godot -- --zoo-case=bank-20427506:befriend_approach --fault=face_foe` |
| 06 | canon:lanudo | turn180_walk | far_from_core | 127 | 0.398 | body | unclear | overlay cluttered, a lag of 0.25 body lengths is not readable from one frame | `godot --path godot -- --zoo-case=canon-lanudo:turn180_walk --fault=far_from_core` |
| 07 | bank:20720509 | fight_bite | fight_slide | 17 | 2.171 | L0 | unclear | slide is an event in time; the body stands | `godot --path godot -- --zoo-case=bank-20720509:fight_bite --fault=fight_slide` |
| 08 | bank:20467101 | slope_down | foot_float | 4 | 0.26 | R0 | false | 4 cm float on a tall many-legged body, feet look planted | `godot --path godot -- --zoo-case=bank-20467101:slope_down --fault=foot_float` |
| 09 | bank:20261207 | climb_down | foot_slide | 40 | 11.762 | L2 | unclear | slide is an event in time | `godot --path godot -- --zoo-case=bank-20261207:climb_down --fault=foot_slide` |
| 10 | bank:20530453 | zigzag_run | foot_under | 0 | 0.953 | R3 | real | the body lies in the ground with its legs hidden inside it | `godot --path godot -- --zoo-case=bank-20530453:zigzag_run --fault=foot_under` |
| 11 | bank:20514615 | turn90_run | hover | 0 | 0.526 | body | real | the body hangs over the ground, its shadow is far below it | `godot --path godot -- --zoo-case=bank-20514615:turn90_run --fault=hover` |
| 12 | bank:20609643 | stopgo | knee_flip | 18 | 1.0 | L0 | real | legs folded into the body at a stop, knee flip flagged on a crumpled pose | `godot --path godot -- --zoo-case=bank-20609643:stopgo --fault=knee_flip` |
| 13 | bank:20467101 | fight_approach | leg_in_body | 4 | 0.214 | R0 | real | legs buried in the body, feet 36 cm under the ground | `godot --path godot -- --zoo-case=bank-20467101:fight_approach --fault=leg_in_body` |
| 14 | canon:tejedora | climb_down | legs_cross | 9 | 0.403 | R0 | unclear | spider-like legs spread wide, the crossing is not visible from the side | `godot --path godot -- --zoo-case=canon-tejedora:climb_down --fault=legs_cross` |
| 15 | bank:20395830 | zigzag_run | overstretch | 45 | 1.038 | L1 | unclear | 1.03 against a 1.02 limit: one long foreleg, marginal | `godot --path godot -- --zoo-case=bank-20395830:zigzag_run --fault=overstretch` |
| 16 | bank:20482939 | fight_dodge | windup_plant | 6 | 1.0 | L0 | unclear | wind-up phase of C with the body mid-stride: cannot judge the feet from one frame | `godot --path godot -- --zoo-case=bank-20482939:fight_dodge --fault=windup_plant` |
| 17 | canon:hondero | jump | accel_spike | 506 | 62.568 | body | unclear | spike is an event in time; the body is mid-jump | `godot --path godot -- --zoo-case=canon-hondero:jump --fault=accel_spike` |
| 18 | bank:20490858 | zigzag_run | body_in_terrain | 82 | 0.039 | body | real | belly lies in the ground, legs hidden | `godot --path godot -- --zoo-case=bank-20490858:zigzag_run --fault=body_in_terrain` |
| 19 | bank:20514615 | dig | dig_no_reach | 15 | 2.792 | body | real | floating legless body, head far from the ground during the dig | `godot --path godot -- --zoo-case=bank-20514615:dig --fault=dig_no_reach` |
| 20 | bank:20435425 | dig | dig_still | 15 | 0.012 | body | unclear | first frame of the dig window, nothing has moved yet | `godot --path godot -- --zoo-case=bank-20435425:dig --fault=dig_still` |
| 21 | bank:20348316 | befriend_approach | face_foe | 333 | 51.827 | body | false | 40.2 degrees against 40: visibly facing the foe | `godot --path godot -- --zoo-case=bank-20348316:befriend_approach --fault=face_foe` |
| 22 | canon:saltarroca | climb_down | far_from_core | 4 | 0.485 | body | unclear | lag from the C position is not readable from one frame | `godot --path godot -- --zoo-case=canon-saltarroca:climb_down --fault=far_from_core` |
| 23 | bank:20411668 | steps | foot_float | 608 | 0.105 | R0 | unclear | 10 cm float at the edge of the steps, the overlay hides the foot | `godot --path godot -- --zoo-case=bank-20411668:steps --fault=foot_float` |
| 24 | bank:20680914 | turn90_sprint | foot_slide | 1 | 74.824 | R2 | unclear | slide is an event in time | `godot --path godot -- --zoo-case=bank-20680914:turn90_sprint --fault=foot_slide` |
| 25 | bank:20609643 | flat_run | foot_under | 12 | 1.305 | L3 | real | feet 45 cm under the ground, body crumpled | `godot --path godot -- --zoo-case=bank-20609643:flat_run --fault=foot_under` |
| 26 | bank:20514615 | slope_up | hover | 0 | 0.362 | body | real | the body hangs over the ground, shadow far below | `godot --path godot -- --zoo-case=bank-20514615:slope_up --fault=hover` |
| 27 | bank:20372073 | fight_retreat | knee_flip | 129 | 1.0 | L0 | real | legs extended far and folded, flagged on a clearly distorted pose | `godot --path godot -- --zoo-case=bank-20372073:fight_retreat --fault=knee_flip` |
| 28 | bank:20324559 | fight_retreat | leg_in_body | 11 | 0.112 | R0 | unclear | legs hang below the body; which check this shows is unclear | `godot --path godot -- --zoo-case=bank-20324559:fight_retreat --fault=leg_in_body` |
| 29 | bank:20482939 | gallop | legs_cross | 7 | 0.312 | R0 | false | 0.08 of the leg length over the midline is at the limit and not visible | `godot --path godot -- --zoo-case=bank-20482939:gallop --fault=legs_cross` |
| 30 | bank:20332478 | zigzag_run | overstretch | 43 | 1.035 | L3 | unclear | 1.02 against 1.02: marginal | `godot --path godot -- --zoo-case=bank-20332478:zigzag_run --fault=overstretch` |
