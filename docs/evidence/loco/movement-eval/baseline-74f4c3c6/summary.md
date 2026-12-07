# Movement eval summary

label `final3`, commit `74f4c3c6`, 84 bodies x 35 courses = 2940 cases (0 with an error or not covered)

wall time 621 s on 6 shards

## By body set: (a) what the player meets, (b) the zoo bodies, (c) the random bank

Set (a) is the one the owner's judgement is about; (b) and (c) are stress. Cases with a broken check, hits per check and mean plausibility per set:

| set | bodies | cases | cases with a broken check | mean plausibility | face_foe | fight_slide | windup_plant | foot_under | foot_float | foot_slide | knee_flip | overstretch | legs_cross | leg_in_body | body_in_terrain | accel_spike | stalled | far_from_core | nan | hover | dig_still | dig_no_reach |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| (a) player-met: the starters + the 15 canon creatures | 17 | 578 | 462 (80 %) | 0.498 | 28 | 9 | 28 | 94 | 141 | 181 | 81 | 15 | 78 | 63 | 25 | 275 | 5 | 183 | 0 | 79 | 0 | 6 |
| (b) zoo: the 7 zoo test bodies | 7 | 238 | 192 (81 %) | 0.566 | 11 | 6 | 11 | 50 | 94 | 74 | 25 | 1 | 55 | 48 | 1 | 164 | 0 | 16 | 0 | 1 | 0 | 1 |
| (c) random: the seeded bank (and fresh bodies) | 60 | 2040 | 1839 (90 %) | 0.552 | 99 | 150 | 62 | 734 | 1352 | 1349 | 608 | 211 | 864 | 1211 | 159 | 1485 | 10 | 91 | 0 | 68 | 2 | 9 |

### Set (a): its 5 worst cases

| # | body | course | broken | plausibility | replay |
|---|---|---|---|---|---|
| 1 | canon:lanudo | fight_dodge | face_foe (73), windup_plant (39), foot_under (27), foot_slide (7), knee_flip (26), legs_cross (13), leg_in_body (40), accel_spike (9), far_from_core (15) | - | `godot --path godot -- --zoo-case=canon-lanudo:fight_dodge` |
| 2 | canon:saltarroca | fight_dodge | face_foe (11), windup_plant (28), foot_under (16), foot_float (3), foot_slide (5), knee_flip (23), legs_cross (10), leg_in_body (15), accel_spike (29), far_from_core (41) | - | `godot --path godot -- --zoo-case=canon-saltarroca:fight_dodge` |
| 3 | canon:vinagron | fight_dodge | face_foe (55), windup_plant (9), foot_under (16), foot_slide (8), knee_flip (47), legs_cross (5), leg_in_body (6), accel_spike (33), far_from_core (28) | - | `godot --path godot -- --zoo-case=canon-vinagron:fight_dodge` |
| 4 | zoo:startB | fight_dodge | face_foe (44), windup_plant (12), foot_under (12), foot_float (6), foot_slide (2), knee_flip (4), legs_cross (82), leg_in_body (5), accel_spike (58), far_from_core (13) | - | `godot --path godot -- --zoo-case=zoo-startB:fight_dodge` |
| 5 | canon:hondero | fight_dodge | face_foe (12), fight_slide (5), windup_plant (16), foot_float (4), foot_slide (12), knee_flip (20), legs_cross (5), accel_spike (16), far_from_core (12) | - | `godot --path godot -- --zoo-case=canon-hondero:fight_dodge` |

Set (a) per course family (cases with a broken check / cases):

| family | cases broken | mean plausibility |
|---|---|---|
| walk and run | 82 / 119 | 0.473 |
| turns and zigzag | 145 / 170 | 0.260 |
| slopes and climbing | 89 / 119 | 0.941 |
| jump, drop, dig | 46 / 51 | 0.695 |
| fight and befriend | 100 / 119 | - |

## Totals

- cases with at least one broken check: **2493 of 2856** (87 %)
- mean plausibility over all cases: **0.544**
- bodies invalid on purpose (cannot stand or the creator would not allow them): **7 of 84**, 238 cases; they cause **887 of 10313 broken-check hits (9 %)**; the tables below keep them in (whether they count is the owner's decision), the last column of the check table counts them apart

- legacy `climb` course (ramps of 10-50 degrees; the 40 and 50 degree ramps are not climbable by any body): 84 cases, 80 with a broken check, mean plausibility 0.990. Kept out of every number above and below; the new `climb_up`, `climb_down` and `climb_side` courses stage the steepest grade each body can take.

### Broken checks (cases broken, by check and course)

| check | total | of which invalid bodies | walk | gallop | turn | steps | flat_walk | flat_trot | flat_run | stopgo | slope_up | slope_down | cross_slope | rough | drop | jump | turn90_walk | turn90_run | turn90_sprint | turn180_walk | turn180_run | turn180_sprint | zigzag_walk | zigzag_run | zigzag_sprint | climb_up | climb_down | climb_side | dig | fight_approach | fight_bite | fight_guard | fight_dodge | fight_retreat | fight_flee | befriend_approach |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| face_foe | 138 | 12 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 54 | . | . | 84 |
| fight_slide | 165 | 12 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 21 | 8 | . | 39 | 28 | 38 | 31 |
| windup_plant | 101 | 9 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 31 | . | 35 | 35 | . | . |
| foot_under | 878 | 53 | . | 8 | . | 50 | . | 28 | 45 | 47 | 3 | 6 | . | 29 | 25 | 38 | 2 | 39 | 50 | 6 | 41 | 56 | 3 | 36 | 51 | 59 | 53 | 50 | . | 21 | 13 | . | 35 | 25 | 36 | 23 |
| foot_float | 1587 | 148 | 44 | 61 | 42 | 57 | 7 | 47 | 51 | 57 | 36 | 58 | 13 | 49 | 44 | 48 | 52 | 53 | 56 | 59 | 66 | 64 | 52 | 59 | 57 | 43 | 61 | 41 | 3 | 47 | 46 | 1 | 61 | 50 | 58 | 44 |
| foot_slide | 1604 | 124 | 32 | 55 | 46 | 58 | 5 | 43 | 52 | 62 | 28 | 55 | 6 | 43 | 33 | 45 | 46 | 57 | 61 | 62 | 73 | 72 | 52 | 58 | 59 | 43 | 64 | 35 | 67 | 39 | 35 | . | 66 | 53 | 59 | 40 |
| knee_flip | 714 | 48 | 2 | 9 | 3 | 27 | 1 | 27 | 42 | 35 | 3 | 14 | 3 | 34 | 5 | 27 | 3 | 28 | 45 | 10 | 37 | 50 | 3 | 27 | 42 | 22 | 53 | 29 | . | 20 | 14 | . | 37 | 17 | 26 | 19 |
| overstretch | 227 | 0 | 1 | . | 1 | 1 | 1 | 10 | 18 | 18 | 3 | 1 | 1 | 14 | 4 | 12 | . | 12 | 20 | 1 | 16 | 20 | . | 15 | 20 | 4 | 3 | 5 | . | 4 | 1 | . | 4 | 2 | 12 | 3 |
| legs_cross | 997 | 118 | 37 | 39 | 48 | 60 | . | . | . | 15 | 5 | 67 | . | . | 6 | 6 | 55 | 38 | 32 | 70 | 65 | 61 | 56 | 40 | 31 | 4 | 69 | 27 | . | 6 | 4 | . | 73 | 21 | 54 | 8 |
| leg_in_body | 1322 | 142 | 28 | 37 | 37 | 49 | 7 | 33 | 49 | 56 | 19 | 46 | 8 | 36 | 19 | 47 | 35 | 54 | 59 | 51 | 60 | 64 | 37 | 52 | 59 | 44 | 57 | 31 | 1 | 34 | 23 | . | 60 | 38 | 54 | 38 |
| body_in_terrain | 185 | 30 | . | 1 | . | 10 | . | 2 | 12 | 8 | . | 2 | . | 2 | 1 | 5 | . | 3 | 11 | . | 5 | 15 | . | 4 | 11 | 41 | 22 | 8 | 1 | 3 | 2 | 1 | 4 | 4 | 3 | 4 |
| accel_spike | 1924 | 160 | 21 | 43 | 46 | 58 | 8 | 42 | 46 | 84 | 46 | 66 | 6 | 46 | 67 | 83 | 58 | 79 | 77 | 67 | 81 | 83 | 53 | 74 | 66 | 53 | 68 | 42 | . | 74 | 76 | . | 81 | 84 | 69 | 77 |
| stalled | 15 | 0 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 7 | 3 | 3 | . | . | . | . | . | 2 | . | . |
| far_from_core | 290 | 19 | 2 | 1 | 3 | 7 | 1 | 1 | 7 | 11 | 3 | 9 | 2 | . | 9 | 10 | 6 | 8 | 12 | 10 | 13 | 16 | 6 | 9 | 6 | 37 | 44 | 6 | . | 8 | 7 | . | 9 | 11 | 6 | 10 |
| nan | 0 | 0 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . |
| hover | 148 | 7 | 3 | 4 | 3 | 3 | 3 | 4 | 4 | 6 | 4 | 7 | 3 | 4 | 6 | 7 | 3 | 4 | 7 | 3 | 4 | 5 | 3 | 4 | 5 | 4 | 6 | 2 | . | 8 | 6 | . | 11 | 4 | 4 | 4 |
| dig_still | 2 | 0 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 2 | . | . | . | . | . | . | . |
| dig_no_reach | 16 | 5 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . | 16 | . | . | . | . | . | . | . |
| (cases) | 2856 | 238 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 | 84 |

### Mean plausibility by course and by body set

| course | all | a player-met | b zoo | c bank | scored cases |
|---|---|---|---|---|---|
| walk | 0.427 | 0.335 | 0.436 | 0.446 | 75 |
| gallop | 0.508 | 0.500 | 0.520 | 0.508 | 75 |
| turn | 0.281 | 0.112 | 0.370 | 0.288 | 50 |
| steps | - | - | - | - | 0 |
| flat_walk | 0.442 | 0.333 | 0.453 | 0.464 | 75 |
| flat_trot | 0.545 | 0.568 | 0.454 | 0.551 | 75 |
| flat_run | 0.531 | 0.545 | 0.432 | 0.540 | 75 |
| stopgo | - | - | - | - | 0 |
| slope_up | 1.000 | 1.000 | 1.000 | 1.000 | 75 |
| slope_down | 0.985 | 1.000 | 1.000 | 0.980 | 75 |
| cross_slope | 0.955 | 0.927 | 0.950 | 0.963 | 84 |
| rough | 0.540 | 0.557 | 0.462 | 0.546 | 75 |
| drop | 0.074 | 0.000 | 0.000 | 0.101 | 19 |
| jump | 0.817 | 0.810 | 0.869 | 0.812 | 75 |
| turn90_walk | 0.362 | 0.350 | 0.457 | 0.355 | 84 |
| turn90_run | 0.289 | 0.227 | 0.322 | 0.303 | 84 |
| turn90_sprint | 0.279 | 0.210 | 0.314 | 0.295 | 84 |
| turn180_walk | 0.292 | 0.285 | 0.360 | 0.286 | 84 |
| turn180_run | 0.332 | 0.279 | 0.377 | 0.342 | 84 |
| turn180_sprint | 0.316 | 0.241 | 0.352 | 0.333 | 84 |
| zigzag_walk | 0.362 | 0.354 | 0.457 | 0.353 | 84 |
| zigzag_run | 0.287 | 0.224 | 0.323 | 0.301 | 84 |
| zigzag_sprint | 0.280 | 0.206 | 0.314 | 0.297 | 84 |
| climb_up | 1.000 | 1.000 | 1.000 | 1.000 | 75 |
| climb_down | 0.998 | 1.000 | 1.000 | 0.997 | 72 |
| climb_side | 0.904 | 0.789 | 0.953 | 0.932 | 81 |
| dig | - | - | - | - | 0 |
| fight_approach | - | - | - | - | 0 |
| fight_bite | - | - | - | - | 0 |
| fight_guard | - | - | - | - | 0 |
| fight_dodge | - | - | - | - | 0 |
| fight_retreat | - | - | - | - | 0 |
| fight_flee | - | - | - | - | 0 |
| befriend_approach | - | - | - | - | 0 |

### Plausible checks (mean score where the check applied)

| check | cases scored | mean score | share at 1.0 | share under 0.5 |
|---|---|---|---|---|
| bob_roll | 424 | 0.802 | 52 % | 4 % |
| com_support | 132 | 0.617 | 27 % | 32 % |
| cross_tilt | 165 | 0.930 | 81 % | 6 % |
| flight_gallop | 149 | 0.629 | 62 % | 38 % |
| gait_froude | 450 | 0.379 | 0 % | 55 % |
| jump_beats | 94 | 0.667 | 1 % | 19 % |
| slope_tilt | 297 | 0.996 | 97 % | 0 % |
| stride_scaling | 450 | 0.261 | 0 % | 72 % |
| turn_lean | 806 | 0.309 | 0 % | 91 % |

### Set-level checks (need several bodies)

- **stop time grows with size**: rank correlation of stop time with hip height over 75 bodies: +0.71 (want above +0.3; Froude scaling says time grows as sqrt(height)) (score 1.00)
- **start time grows with size**: rank correlation of start time with hip height over 75 bodies: +0.71 (score 1.00)
- **no extra crouch on a slope**: 146 of 150 (body, slope course) pairs keep the leg extension within 0.05 of flat walking (score 0.97)

## The 10 worst cases (at most 3 per course)

Ranked by severity (each broken check counts up to 1, full weight when it shows in 5 % of the frames) + (1 - plausibility). Contact sheets are made by `make godot-motion-eval-full` (software GL) into `sheets/`.

| # | body | course | broken | plausibility | sheet | replay |
|---|---|---|---|---|---|---|
| 1 | bank:20269126 | fight_dodge | face_foe (72), fight_slide (16), windup_plant (12), foot_under (12), foot_float (129), foot_slide (38), knee_flip (15), legs_cross (88), leg_in_body (65), accel_spike (29) | - | sheets/01_bank-20269126_fight_dodge.jpg | `godot --path godot -- --zoo-case=bank-20269126:fight_dodge` |
| 2 | bank:20657157 | fight_flee | fight_slide (18), foot_under (97), foot_float (183), foot_slide (118), knee_flip (50), overstretch (22), legs_cross (15), leg_in_body (156), accel_spike (31) | - | sheets/02_bank-20657157_fight_flee.jpg | `godot --path godot -- --zoo-case=bank-20657157:fight_flee` |
| 3 | bank:20467101 | fight_dodge | face_foe (33), fight_slide (13), windup_plant (12), foot_under (10), foot_float (119), foot_slide (24), knee_flip (16), legs_cross (67), leg_in_body (47), accel_spike (47) | - | sheets/03_bank-20467101_fight_dodge.jpg | `godot --path godot -- --zoo-case=bank-20467101:fight_dodge` |
| 4 | bank:20696752 | fight_dodge | face_foe (46), fight_slide (10), windup_plant (12), foot_under (11), foot_float (149), foot_slide (29), knee_flip (17), legs_cross (68), leg_in_body (70), accel_spike (37) | - | sheets/04_bank-20696752_fight_dodge.jpg | `godot --path godot -- --zoo-case=bank-20696752:fight_dodge` |
| 5 | bank:20554210 | fight_flee | fight_slide (13), foot_under (35), foot_float (156), foot_slide (39), knee_flip (20), overstretch (13), legs_cross (51), leg_in_body (43), accel_spike (64) | - | sheets/05_bank-20554210_fight_flee.jpg | `godot --path godot -- --zoo-case=bank-20554210:fight_flee` |
| 6 | bank:20372073 | fight_flee | fight_slide (10), foot_under (32), foot_float (165), foot_slide (106), knee_flip (22), overstretch (51), legs_cross (23), leg_in_body (101), accel_spike (16) | - | sheets/06_bank-20372073_fight_flee.jpg | `godot --path godot -- --zoo-case=bank-20372073:fight_flee` |
| 7 | bank:20728428 | turn180_sprint | foot_under (204), foot_float (164), foot_slide (132), knee_flip (60), overstretch (15), legs_cross (20), leg_in_body (58), body_in_terrain (56), accel_spike (72) | 0.34 | sheets/07_bank-20728428_turn180_sprint.jpg | `godot --path godot -- --zoo-case=bank-20728428:turn180_sprint` |
| 8 | bank:20554210 | zigzag_sprint | foot_under (139), foot_float (297), foot_slide (165), knee_flip (45), overstretch (63), legs_cross (35), leg_in_body (114), accel_spike (27) | 0.31 | sheets/08_bank-20554210_zigzag_sprint.jpg | `godot --path godot -- --zoo-case=bank-20554210:zigzag_sprint` |
| 9 | bank:20554210 | turn90_sprint | foot_under (175), foot_float (341), foot_slide (188), knee_flip (56), overstretch (88), legs_cross (27), leg_in_body (101), accel_spike (46) | 0.35 | sheets/09_bank-20554210_turn90_sprint.jpg | `godot --path godot -- --zoo-case=bank-20554210:turn90_sprint` |
| 10 | bank:20554210 | turn180_sprint | foot_under (172), foot_float (387), foot_slide (185), knee_flip (52), overstretch (87), legs_cross (82), leg_in_body (135), accel_spike (48) | 0.36 | sheets/10_bank-20554210_turn180_sprint.jpg | `godot --path godot -- --zoo-case=bank-20554210:turn180_sprint` |

### Worst case of each course (no sheet; replay with the command shown, or `tools/loco/motion_eval.py report <label> <body> <course>`)

- walk: bank:20419587 (severity 5.5, broken 6, plausibility 0.33)  `godot --path godot -- --zoo-case=bank-20419587:walk`
- gallop: bank:20482939 (severity 7.1, broken 7, plausibility 0.37)  `godot --path godot -- --zoo-case=bank-20482939:gallop`
- turn: bank:20419587 (severity 4.4, broken 5, plausibility -)  `godot --path godot -- --zoo-case=bank-20419587:turn`
- steps: bank:20546291 (severity 6.5, broken 8, plausibility -)  `godot --path godot -- --zoo-case=bank-20546291:steps`
- flat_walk: bank:20419587 (severity 4.6, broken 5, plausibility 0.33)  `godot --path godot -- --zoo-case=bank-20419587:flat_walk`
- flat_trot: bank:20554210 (severity 7.6, broken 7, plausibility 0.43)  `godot --path godot -- --zoo-case=bank-20554210:flat_trot`
- flat_run: bank:20728428 (severity 8.2, broken 8, plausibility 0.47)  `godot --path godot -- --zoo-case=bank-20728428:flat_run`
- stopgo: bank:20316640 (severity 7.6, broken 8, plausibility -)  `godot --path godot -- --zoo-case=bank-20316640:stopgo`
- slope_up: bank:20419587 (severity 3.9, broken 4, plausibility 1.00)  `godot --path godot -- --zoo-case=bank-20419587:slope_up`
- slope_down: bank:20419587 (severity 4.4, broken 6, plausibility 0.96)  `godot --path godot -- --zoo-case=bank-20419587:slope_down`
- cross_slope: bank:20419587 (severity 4.1, broken 4, plausibility 0.39)  `godot --path godot -- --zoo-case=bank-20419587:cross_slope`
- rough: bank:20554210 (severity 7.4, broken 7, plausibility 0.42)  `godot --path godot -- --zoo-case=bank-20554210:rough`
- drop: canon:tejedora (severity 4.6, broken 5, plausibility -)  `godot --path godot -- --zoo-case=canon-tejedora:drop`
- jump: bank:20554210 (severity 7.4, broken 7, plausibility 0.63)  `godot --path godot -- --zoo-case=bank-20554210:jump`
- turn90_walk: bank:20419587 (severity 4.9, broken 5, plausibility 0.72)  `godot --path godot -- --zoo-case=bank-20419587:turn90_walk`
- turn90_run: bank:20657157 (severity 8.5, broken 8, plausibility 0.29)  `godot --path godot -- --zoo-case=bank-20657157:turn90_run`
- turn90_sprint: bank:20554210 (severity 8.7, broken 8, plausibility 0.35)  `godot --path godot -- --zoo-case=bank-20554210:turn90_sprint`
- turn180_walk: bank:20316640 (severity 5.6, broken 7, plausibility 0.16)  `godot --path godot -- --zoo-case=bank-20316640:turn180_walk`
- turn180_run: bank:20657157 (severity 8.6, broken 8, plausibility 0.32)  `godot --path godot -- --zoo-case=bank-20657157:turn180_run`
- turn180_sprint: bank:20728428 (severity 9.0, broken 9, plausibility 0.34)  `godot --path godot -- --zoo-case=bank-20728428:turn180_sprint`
- zigzag_walk: bank:20316640 (severity 5.7, broken 5, plausibility 0.29)  `godot --path godot -- --zoo-case=bank-20316640:zigzag_walk`
- zigzag_run: bank:20554210 (severity 8.5, broken 8, plausibility 0.30)  `godot --path godot -- --zoo-case=bank-20554210:zigzag_run`
- zigzag_sprint: bank:20554210 (severity 8.7, broken 8, plausibility 0.31)  `godot --path godot -- --zoo-case=bank-20554210:zigzag_sprint`
- climb_up: bank:20577967 (severity 7.2, broken 8, plausibility 1.00)  `godot --path godot -- --zoo-case=bank-20577967:climb_up`
- climb_down: bank:20395830 (severity 8.2, broken 10, plausibility 1.00)  `godot --path godot -- --zoo-case=bank-20395830:climb_down`
- climb_side: bank:20554210 (severity 7.1, broken 8, plausibility 1.00)  `godot --path godot -- --zoo-case=bank-20554210:climb_side`
- dig: bank:20316640 (severity 2.5, broken 2, plausibility -)  `godot --path godot -- --zoo-case=bank-20316640:dig`
- fight_approach: bank:20316640 (severity 6.4, broken 7, plausibility -)  `godot --path godot -- --zoo-case=bank-20316640:fight_approach`
- fight_bite: bank:20665076 (severity 6.4, broken 6, plausibility -)  `godot --path godot -- --zoo-case=bank-20665076:fight_bite`
- fight_guard: canon:globo (severity 1.5, broken 1, plausibility -)  `godot --path godot -- --zoo-case=canon-globo:fight_guard`
- fight_dodge: bank:20269126 (severity 9.6, broken 10, plausibility -)  `godot --path godot -- --zoo-case=bank-20269126:fight_dodge`
- fight_retreat: bank:20530453 (severity 6.3, broken 9, plausibility -)  `godot --path godot -- --zoo-case=bank-20530453:fight_retreat`
- fight_flee: bank:20657157 (severity 9.5, broken 9, plausibility -)  `godot --path godot -- --zoo-case=bank-20657157:fight_flee`
- befriend_approach: bank:20316640 (severity 7.0, broken 9, plausibility -)  `godot --path godot -- --zoo-case=bank-20316640:befriend_approach`

## Body x course (broken checks / plausibility)

Cell: `n/p` = number of broken checks / plausibility 0-1 (`-` = no scored check applied, blank = not run).

| body | what | walk | gallop | turn | steps | flat_walk | flat_trot | flat_run | stopgo | slope_up | slope_down | cross_slope | rough | drop | jump | turn90_walk | turn90_run | turn90_sprint | turn180_walk | turn180_run | turn180_sprint | zigzag_walk | zigzag_run | zigzag_sprint | climb_up | climb_down | climb_side | dig | fight_approach | fight_bite | fight_guard | fight_dodge | fight_retreat | fight_flee | befriend_approach | broken | plaus |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| bank:20261207 | 6 legs | 1/.56 | 3/.60 | 5/.21 | 6/- | 0/.57 | 3/.64 | 5/.66 | 4/- | 2/1 | 5/1 | 0/1 | 3/.63 | 3/- | 3/1.00 | 4/.28 | 3/.28 | 5/.28 | 5/.19 | 5/.31 | 6/.33 | 4/.28 | 3/.27 | 5/.30 | 5/1 | 8/1 | 4/1 | 1/- | 3/- | 2/- | 0/- | 6/- | 3/- | 6/- | 4/- | 125 | 0.58 |
| bank:20269126 | 8 legs | 2/.53 | 6/.22 | 0/- | 5/- | 0/.51 | 5/.39 | 5/.50 | 6/- | 0/1 | 4/1 | 0/1 | 5/.37 | 1/- | 6/.69 | 4/.28 | 7/.25 | 6/.27 | 5/.21 | 7/.34 | 7/.33 | 3/.28 | 7/.28 | 7/.27 | 3/1 | 7/1 | 2/1 | 1/- | 7/- | 6/- | 0/- | 10/- | 9/- | 8/- | 8/- | 159 | 0.53 |
| bank:20277045 | 0 legs; lopsided | 0/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 1/- | 0/- | 1/- | 0/.89 | 0/- | 1/- | 1/- | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 2/- | 2/- | 1/.30 | 1/- | 1/- | 1/- | 0/- | 2/- | 1/- | 1/- | 2/- | 25 | 0.11 |
| bank:20284964 | 8 legs; tail, arms | 3/.51 | 3/.54 | 5/.19 | 7/- | 0/.52 | 6/.74 | 5/.69 | 6/- | 4/1 | 5/1 | 0/1 | 5/.73 | 4/- | 6/.68 | 5/.28 | 7/.32 | 7/.28 | 5/.20 | 7/.32 | 7/.33 | 5/.27 | 7/.33 | 5/.30 | 6/1 | 8/1 | 3/1 | 1/- | 6/- | 6/- | 0/- | 9/- | 7/- | 8/- | 8/- | 176 | 0.58 |
| bank:20292883 | 4 legs; tail | 5/.33 | 4/.25 | 5/.42 | 8/- | 0/.38 | 1/.25 | 6/.35 | 5/- | 2/1 | 5/1 | 0/1 | 1/.24 | 2/- | 3/.99 | 5/.48 | 4/.34 | 7/.34 | 5/.43 | 7/.40 | 7/.36 | 5/.48 | 5/.34 | 7/.34 | 3/1 | 7/1 | 1/1 | 2/- | 3/- | 4/- | 0/- | 9/- | 4/- | 5/- | 4/- | 141 | 0.55 |
| bank:20300802 | 4 legs; neck, tail, arms | 2/.27 | 4/.28 | 5/.50 | 6/- | 0/.48 | 1/.25 | 2/.17 | 3/- | 2/1 | 4/1 | 0/1 | 1/.25 | 2/.00 | 2/1.00 | 4/.46 | 5/.35 | 7/.36 | 5/.50 | 6/.42 | 8/.40 | 4/.45 | 5/.35 | 5/.36 | 6/1 | 5/1 | 5/1 | 1/- | 2/- | 1/- | 0/- | 4/- | 4/- | 5/- | 2/- | 118 | 0.54 |
| bank:20308721 | 6 legs; tail, heavy_head, lopsided | 1/.47 | 7/.34 | 2/- | 3/- | 0/.43 | 5/.57 | 5/.62 | 6/- | 0/1 | 4/1 | 0/1 | 6/.56 | 0/- | 6/.76 | 1/.28 | 6/.29 | 5/.21 | 3/.17 | 7/.37 | 7/.35 | 1/.27 | 5/.27 | 6/.23 | 7/1 | 7/1 | 1/1 | 1/- | 4/- | 2/- | 0/- | 10/- | 5/- | 6/- | 6/- | 135 | 0.55 |
| bank:20316640 | 6 legs; neck, lopsided; INVALID | 4/.31 | 6/.61 | 5/.19 | 6/- | 0/.31 | 5/.77 | 6/.79 | 8/- | 4/1 | 6/1 | 1/1 | 6/.75 | 4/- | 8/.65 | 5/.29 | 8/.31 | 8/.28 | 7/.16 | 8/.32 | 8/.32 | 5/.29 | 8/.30 | 6/.29 | 6/1 | 9/1 | 6/1 | 2/- | 7/- | 4/- | 0/- | 8/- | 7/- | 8/- | 9/- | 198 | 0.56 |
| bank:20324559 | 4 legs; neck | 2/.40 | 5/.80 | 4/.32 | 5/- | 1/.42 | 3/.42 | 5/.48 | 5/- | 1/1 | 6/1 | 1/1 | 5/.47 | 1/- | 5/.65 | 4/.52 | 5/.32 | 7/.30 | 5/.35 | 6/.39 | 7/.33 | 5/.52 | 6/.32 | 6/.30 | 5/1 | 6/1 | 3/1 | 1/- | 3/- | 3/- | 0/- | 9/- | 6/- | 5/- | 3/- | 144 | 0.58 |
| bank:20332478 | 8 legs; tail | 2/.51 | 2/.42 | 4/.27 | 5/- | 0/.45 | 5/.55 | 5/.37 | 4/- | 3/1 | 4/1 | 0/1 | 5/.56 | 4/.00 | 5/.93 | 2/.27 | 5/.27 | 5/.28 | 4/.29 | 4/.31 | 6/.32 | 2/.28 | 5/.28 | 5/.29 | 4/1 | 6/1 | 4/1 | 1/- | 3/- | 2/- | 0/- | 5/- | 3/- | 3/- | 4/- | 121 | 0.53 |
| bank:20340397 | 4 legs; heavy_head | 2/.41 | 4/.26 | 3/.38 | 7/- | 0/.43 | 0/.25 | 2/.20 | 4/- | 1/1 | 5/1 | 0/1 | 3/.19 | 1/- | 2/.99 | 2/.50 | 5/.32 | 3/.33 | 5/.49 | 4/.39 | 6/.36 | 3/.50 | 4/.32 | 3/.32 | 2/1 | 7/1 | 1/1 | 1/- | 1/- | 1/- | 0/- | 6/- | 1/- | 2/- | 2/- | 93 | 0.55 |
| bank:20348316 | 2 legs; tail, lopsided; INVALID | 3/.33 | 4/.87 | 3/.54 | 3/- | 1/.42 | 1/.78 | 1/.82 | 3/- | 3/1 | 2/1 | 1/.73 | 1/.78 | 2/.00 | 1/.95 | 3/.76 | 4/.58 | 4/.58 | 3/.52 | 3/.62 | 4/.64 | 3/.77 | 4/.58 | 4/.59 | 2/1 | 3/1.00 | 3/.75 | 1/- | 1/- | 2/- | 0/- | 5/- | 3/- | 1/- | 2/- | 84 | 0.69 |
| bank:20356235 | 6 legs | 2/.57 | 3/.44 | 4/.28 | 4/- | 0/.52 | 4/.63 | 5/.46 | 5/- | 2/1 | 4/1 | 0/1 | 5/.47 | 3/.00 | 5/.86 | 3/.29 | 4/.30 | 6/.33 | 3/.29 | 6/.33 | 6/.36 | 3/.28 | 4/.29 | 6/.30 | 4/1 | 7/1 | 4/1 | 1/- | 4/- | 1/- | 0/- | 4/- | 3/- | 6/- | 6/- | 127 | 0.54 |
| bank:20364154 | 8 legs; lopsided | 3/.29 | 2/.45 | 4/.23 | 5/- | 0/.28 | 4/.51 | 6/.44 | 4/- | 0/1 | 4/1 | 1/1 | 4/.51 | 3/.00 | 5/.86 | 3/.25 | 5/.26 | 6/.27 | 4/.24 | 6/.29 | 6/.32 | 3/.24 | 5/.27 | 6/.28 | 2/1 | 8/1 | 4/1 | 1/- | 1/- | 0/- | 0/- | 5/- | 4/- | 5/- | 2/- | 121 | 0.50 |
| bank:20372073 | 6 legs; tail | 3/.58 | 5/.59 | 5/.30 | 7/- | 0/.57 | 7/.62 | 6/.61 | 7/- | 4/1 | 4/1 | 0/1 | 7/.62 | 5/- | 7/.73 | 4/.30 | 8/.34 | 7/.33 | 5/.32 | 8/.35 | 8/.39 | 5/.30 | 8/.31 | 8/.35 | 7/1 | 9/1 | 8/1 | 1/- | 6/- | 3/- | 0/- | 9/- | 7/- | 9/- | 7/- | 194 | 0.59 |
| bank:20379992 | 6 legs; tail | 2/.60 | 5/.59 | 0/- | 5/- | 0/.62 | 6/.76 | 5/.74 | 6/- | 0/1 | 5/1 | 0/1 | 6/.70 | 1/- | 6/.72 | 3/.27 | 7/.29 | 6/.24 | 5/.15 | 7/.37 | 7/.32 | 3/.27 | 7/.30 | 6/.27 | 5/1 | 9/1 | 4/1 | 1/- | 7/- | 5/- | 0/- | 10/- | 7/- | 8/- | 7/- | 161 | 0.60 |
| bank:20387911 | 6 legs | 4/.57 | 4/.44 | 4/.27 | 7/- | 0/.62 | 3/.64 | 7/.74 | 6/- | 4/1 | 4/1 | 0/1 | 3/.64 | 5/.00 | 4/.99 | 4/.26 | 4/.30 | 7/.34 | 4/.29 | 6/.33 | 8/.37 | 4/.27 | 5/.29 | 7/.32 | 7/1 | 9/1 | 7/1 | 1/- | 3/- | 3/- | 0/- | 6/- | 4/- | 6/- | 5/- | 155 | 0.57 |
| bank:20395830 | 6 legs; arms | 4/.57 | 4/.61 | 5/.19 | 6/- | 0/.58 | 7/.46 | 7/.68 | 7/- | 3/1 | 5/1 | 0/1 | 7/.46 | 4/- | 4/.85 | 4/.28 | 4/.28 | 7/.27 | 5/.19 | 7/.29 | 8/.36 | 4/.28 | 5/.28 | 7/.29 | 7/1 | 10/1 | 6/1 | 1/- | 5/- | 4/- | 0/- | 7/- | 4/- | 8/- | 6/- | 172 | 0.56 |
| bank:20403749 | 4 legs; neck, tail | 3/.30 | 4/.33 | 5/.51 | 7/- | 0/.38 | 0/.25 | 4/.25 | 4/- | 2/1 | 5/1 | 0/1 | 3/.22 | 4/.41 | 3/.98 | 5/.49 | 4/.38 | 4/.40 | 5/.55 | 6/.43 | 6/.43 | 5/.49 | 4/.36 | 6/.38 | 6/1 | 7/- | 4/- | 1/- | 1/- | 1/- | 0/- | 5/- | 1/- | 7/- | 3/- | 125 | 0.52 |
| bank:20411668 | 4 legs; neck | 1/.43 | 5/.81 | 1/- | 5/- | 1/.42 | 3/.50 | 5/.55 | 6/- | 2/1 | 5/1 | 1/1 | 4/.57 | 2/- | 4/.71 | 2/.49 | 5/.30 | 6/.28 | 4/.38 | 6/.35 | 6/.31 | 3/.50 | 4/.31 | 6/.27 | 6/1 | 5/1 | 3/1 | 1/- | 3/- | 4/- | 0/- | 10/- | 5/- | 6/- | 7/- | 137 | 0.60 |
| bank:20419587 | 2 legs; arms; INVALID | 6/.33 | 2/.88 | 5/- | 6/- | 5/.33 | 1/.86 | 3/.80 | 6/- | 4/1 | 6/.96 | 4/.39 | 1/.89 | 5/- | 3/.89 | 5/.72 | 4/.48 | 8/.47 | 5/.77 | 7/.56 | 7/.50 | 6/.71 | 4/.49 | 5/.47 | 5/1 | 4/.98 | 4/.66 | 1/- | 4/- | 6/- | 0/- | 9/- | 8/- | 6/- | 5/- | 160 | 0.69 |
| bank:20427506 | 0 legs; tail, arms | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 1/- | 1/- | 0/- | 1/- | 0/.89 | 0/- | 2/- | 2/- | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 2/- | 1/- | 1/.30 | 1/- | 1/- | 1/- | 0/- | 2/- | 1/- | 1/- | 2/- | 27 | 0.11 |
| bank:20435425 | 4 legs; tail, heavy_head | 1/.50 | 5/.81 | 2/- | 4/- | 1/.52 | 5/.72 | 5/.60 | 6/- | 2/1 | 3/1 | 1/1 | 4/.66 | 1/- | 6/.62 | 3/.49 | 6/.30 | 6/.29 | 5/.35 | 6/.35 | 6/.31 | 3/.49 | 6/.30 | 6/.28 | 2/1 | 6/1 | 3/1 | 2/- | 5/- | 6/- | 0/- | 7/- | 6/- | 6/- | 4/- | 140 | 0.62 |
| bank:20443344 | 4 legs; tail, lopsided; INVALID | 4/.27 | 3/.25 | 5/.36 | 5/- | 0/.29 | 0/.26 | 3/.32 | 5/- | 2/1 | 5/1 | 0/1 | 0/.19 | 2/- | 3/1.00 | 5/.52 | 6/.35 | 6/.35 | 5/.34 | 7/.42 | 6/.40 | 5/.53 | 6/.36 | 7/.36 | 5/1 | 8/1 | 3/1 | 2/- | 2/- | 2/- | 0/- | 6/- | 2/- | 6/- | 3/- | 129 | 0.55 |
| bank:20451263 | 4 legs; arms | 2/.51 | 5/.81 | 1/- | 5/- | 1/.53 | 0/.89 | 4/.85 | 5/- | 2/1 | 3/1 | 1/1 | 1/.81 | 3/- | 2/.88 | 3/.51 | 5/.29 | 6/.26 | 4/.31 | 6/.32 | 6/.29 | 3/.46 | 6/.29 | 6/.26 | 3/1 | 4/1 | 4/1 | 1/- | 2/- | 4/- | 0/- | 9/- | 4/- | 3/- | 4/- | 118 | 0.65 |
| bank:20459182 | 4 legs; neck, tail | 2/.39 | 5/.79 | 5/.35 | 8/- | 2/.38 | 5/.55 | 5/.55 | 6/- | 2/1 | 4/1 | 4/1 | 5/.65 | 2/- | 5/.61 | 3/.51 | 6/.30 | 6/.29 | 5/.44 | 6/.37 | 7/.32 | 2/.50 | 6/.30 | 6/.28 | 6/1 | 5/1 | 3/1 | 1/- | 4/- | 6/- | 0/- | 11/- | 5/- | 7/- | 5/- | 160 | 0.59 |
| bank:20467101 | 8 legs; heavy_head | 4/.47 | 4/.55 | 4/.23 | 4/- | 1/.46 | 5/.72 | 5/.62 | 7/- | 3/1 | 5/1 | 0/1 | 5/.67 | 4/- | 7/.77 | 5/.27 | 7/.31 | 7/.27 | 5/.22 | 7/.34 | 7/.34 | 5/.25 | 7/.30 | 7/.27 | 6/1 | 9/1 | 2/1 | 1/- | 6/- | 7/- | 0/- | 10/- | 9/- | 7/- | 8/- | 180 | 0.57 |
| bank:20475020 | 6 legs | 1/.57 | 3/.60 | 5/.24 | 6/- | 0/.57 | 3/.62 | 6/.60 | 4/- | 1/1 | 5/1 | 0/1 | 6/.45 | 3/- | 4/.83 | 4/.26 | 4/.27 | 6/.25 | 5/.21 | 5/.32 | 7/.28 | 5/.27 | 4/.27 | 5/.25 | 5/1 | 7/1 | 4/1 | 1/- | 4/- | 4/- | 0/- | 7/- | 5/- | 6/- | 6/- | 141 | 0.56 |
| bank:20482939 | 8 legs; neck | 3/.52 | 7/.37 | 4/- | 6/- | 0/.55 | 6/.66 | 6/.53 | 8/- | 4/1 | 5/1 | 0/1 | 6/.69 | 4/- | 7/.61 | 5/.28 | 8/.31 | 8/.29 | 5/.21 | 8/.29 | 8/.31 | 5/.29 | 8/.31 | 7/.29 | 7/1 | 7/1 | 3/1 | 1/- | 7/- | 7/- | 0/- | 9/- | 8/- | 9/- | 8/- | 194 | 0.57 |
| bank:20490858 | 4 legs; tail, arms | 5/.29 | 5/.25 | 5/.35 | 5/- | 1/.38 | 3/.23 | 6/.34 | 7/- | 2/1 | 6/1 | 0/1 | 0/.21 | 2/- | 4/.99 | 5/.49 | 4/.36 | 6/.37 | 5/.39 | 8/.42 | 8/.41 | 5/.49 | 6/.36 | 7/.37 | 4/1 | 8/1 | 4/1 | 1/- | 3/- | 1/- | 0/- | 8/- | 5/- | 5/- | 2/- | 146 | 0.55 |
| bank:20498777 | 6 legs; arms | 1/.56 | 4/.60 | 5/.18 | 6/- | 0/.60 | 3/.64 | 7/.52 | 5/- | 2/1 | 5/1 | 0/1 | 3/.64 | 4/- | 4/1.00 | 3/.28 | 4/.27 | 7/.27 | 5/.17 | 6/.30 | 8/.31 | 4/.28 | 4/.27 | 7/.27 | 6/1 | 8/1 | 5/1 | 1/- | 5/- | 4/- | 0/- | 7/- | 3/- | 5/- | 6/- | 147 | 0.57 |
| bank:20506696 | 8 legs; tail | 3/.48 | 3/.41 | 4/.25 | 6/- | 0/.50 | 3/.41 | 7/.38 | 6/- | 3/1 | 4/1 | 0/1 | 4/.60 | 4/.00 | 4/.64 | 4/.27 | 4/.29 | 7/.31 | 4/.29 | 7/.32 | 8/.33 | 5/.27 | 7/.28 | 7/.30 | 5/1 | 8/1 | 6/1 | 1/- | 3/- | 2/- | 0/- | 7/- | 3/- | 7/- | 4/- | 150 | 0.51 |
| bank:20514615 | 0 legs; neck, tail, heavy_head | 1/- | 1/- | 1/.00 | 2/- | 1/- | 1/- | 1/- | 2/- | 2/- | 2/- | 1/.89 | 1/- | 2/- | 2/- | 2/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 4/- | 2/- | 3/.45 | 1/- | 2/- | 2/- | 0/- | 2/- | 2/- | 1/- | 3/- | 58 | 0.11 |
| bank:20522534 | 8 legs | 4/.51 | 4/.55 | 6/.24 | 7/- | 1/.56 | 5/.73 | 6/.68 | 7/- | 4/1 | 5/1 | 1/1 | 6/.75 | 6/- | 6/.76 | 5/.28 | 7/.31 | 9/.30 | 6/.17 | 7/.33 | 9/.33 | 5/.28 | 7/.31 | 8/.31 | 7/1 | 8/1 | 3/1 | 1/- | 7/- | 7/- | 0/- | 9/- | 7/- | 8/- | 8/- | 196 | 0.58 |
| bank:20530453 | 8 legs; tail | 3/.52 | 7/.46 | 5/- | 7/- | 0/.55 | 5/.64 | 6/.58 | 7/- | 2/1 | 5/1 | 1/1 | 5/.66 | 2/- | 6/.73 | 4/.28 | 7/.29 | 7/.27 | 5/.12 | 7/.29 | 8/.30 | 4/.28 | 7/.31 | 6/.28 | 7/1 | 7/1 | 2/1 | 1/- | 7/- | 8/- | 0/- | 9/- | 9/- | 8/- | 9/- | 183 | 0.57 |
| bank:20538372 | 4 legs; neck, tail | 5/.25 | 5/.28 | 5/.50 | 7/- | 1/.38 | 1/.25 | 1/.23 | 5/- | 2/1 | 5/1 | 0/1 | 1/.25 | 2/.00 | 2/.99 | 5/.48 | 4/.38 | 4/.38 | 5/.57 | 6/.42 | 7/.42 | 5/.49 | 5/.38 | 4/.38 | 5/1 | 6/- | 3/- | 1/- | 1/- | 1/- | 0/- | 4/- | 2/- | 5/- | 4/- | 119 | 0.50 |
| bank:20546291 | 4 legs; neck | 5/.35 | 4/.25 | 5/.40 | 8/- | 0/.38 | 0/.25 | 6/.24 | 2/- | 1/1 | 5/1 | 0/1 | 1/.24 | 1/- | 3/.72 | 5/.48 | 4/.32 | 7/.33 | 5/.30 | 5/.43 | 7/.36 | 5/.49 | 4/.33 | 7/.34 | 3/1 | 7/1 | 1/1 | 1/- | 1/- | 1/- | 0/- | 6/- | 1/- | 6/- | 3/- | 120 | 0.53 |
| bank:20554210 | 8 legs; neck, heavy_head, arms | 4/.49 | 4/.42 | 4/.30 | 6/- | 1/.48 | 7/.43 | 7/.61 | 7/- | 6/1 | 4/1 | 2/1 | 7/.42 | 6/.00 | 7/.63 | 4/.28 | 8/.30 | 8/.35 | 4/.32 | 8/.35 | 8/.36 | 4/.28 | 8/.30 | 8/.31 | 7/1 | 9/1 | 8/1 | 1/- | 4/- | 5/- | 0/- | 8/- | 7/- | 9/- | 6/- | 196 | 0.53 |
| bank:20562129 | 0 legs; neck | 0/- | 0/- | 0/.00 | 2/- | 0/- | 0/- | 0/- | 1/- | 2/- | 2/- | 0/.89 | 0/- | 2/- | 2/- | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 3/- | 2/- | 2/.44 | 1/- | 1/- | 1/- | 0/- | 1/- | 1/- | 1/- | 2/- | 32 | 0.11 |
| bank:20570048 | 6 legs; neck | 3/.56 | 4/.61 | 5/.18 | 7/- | 0/.57 | 6/.70 | 6/.79 | 6/- | 3/1 | 5/1 | 0/1 | 6/.67 | 3/- | 6/.94 | 5/.28 | 7/.32 | 7/.24 | 6/.29 | 7/.33 | 8/.33 | 5/.28 | 7/.29 | 8/.30 | 7/1 | 9/1 | 4/1 | 1/- | 6/- | 6/- | 0/- | 9/- | 4/- | 8/- | 8/- | 182 | 0.59 |
| bank:20577967 | 8 legs; tail, arms | 0/.43 | 6/.22 | 0/- | 1/- | 0/.43 | 6/.31 | 6/.24 | 6/- | 0/1 | 4/1 | 0/1 | 6/.36 | 2/- | 6/.64 | 3/.29 | 6/.24 | 7/.25 | 3/.16 | 7/.34 | 7/.27 | 3/.29 | 7/.26 | 7/.28 | 8/1 | 5/1 | 1/1 | 1/- | 6/- | 5/- | 0/- | 10/- | 7/- | 8/- | 8/- | 152 | 0.50 |
| bank:20585886 | 2 legs; neck, tail; INVALID | 2/.37 | 3/.33 | 4/.71 | 4/- | 0/.35 | 1/.85 | 1/.79 | 3/- | 1/1 | 4/.90 | 1/.62 | 1/.85 | 4/1 | 1/.84 | 4/.76 | 2/.62 | 2/.64 | 4/.82 | 4/.70 | 5/.68 | 3/.76 | 3/.63 | 3/.60 | 2/1 | 3/.89 | 2/.64 | 1/- | 1/- | 1/- | 0/- | 3/- | 2/- | 4/- | 2/- | 81 | 0.72 |
| bank:20593805 | 4 legs; tail, arms | 2/.27 | 3/.25 | 5/.47 | 6/- | 1/.39 | 1/.25 | 1/.25 | 4/- | 1/1 | 3/1 | 1/1 | 1/.25 | 2/.00 | 2/1.00 | 3/.46 | 5/.37 | 4/.38 | 5/.53 | 6/.44 | 6/.41 | 3/.46 | 3/.36 | 4/.37 | 4/1 | 5/- | 4/- | 1/- | 1/- | 1/- | 0/- | 6/- | 1/- | 4/- | 3/- | 102 | 0.49 |
| bank:20601724 | 8 legs; arms | 2/.51 | 2/.41 | 4/.28 | 5/- | 0/.49 | 2/.56 | 5/.37 | 3/- | 3/1 | 4/1 | 0/1 | 5/.57 | 4/.00 | 3/1.00 | 4/.28 | 3/.28 | 6/.28 | 4/.30 | 6/.31 | 6/.33 | 3/.28 | 3/.28 | 6/.29 | 5/1 | 7/1 | 5/1 | 1/- | 3/- | 2/- | 0/- | 6/- | 4/- | 4/- | 4/- | 124 | 0.53 |
| bank:20609643 | 8 legs; tail | 3/.51 | 2/.49 | 4/.19 | 6/- | 0/.48 | 7/.37 | 7/.37 | 7/- | 4/1 | 5/1 | 0/1 | 7/.37 | 3/- | 7/.73 | 4/.28 | 7/.30 | 7/.29 | 5/.20 | 8/.35 | 8/.32 | 4/.28 | 8/.29 | 7/.28 | 5/1 | 7/1 | 3/1 | 1/- | 5/- | 4/- | 0/- | 8/- | 5/- | 9/- | 6/- | 173 | 0.53 |
| bank:20617562 | 6 legs; arms | 1/.55 | 3/.61 | 5/.18 | 6/- | 0/.59 | 3/.63 | 7/.58 | 6/- | 1/1 | 5/1 | 0/1 | 5/.63 | 4/- | 5/1.00 | 3/.27 | 5/.28 | 7/.26 | 5/.23 | 6/.28 | 8/.31 | 4/.28 | 4/.27 | 7/.28 | 6/1 | 8/1 | 5/1 | 1/- | 5/- | 3/- | 0/- | 6/- | 4/- | 6/- | 6/- | 150 | 0.58 |
| bank:20625481 | 8 legs | 4/.51 | 4/.53 | 5/.19 | 6/- | 0/.54 | 5/.65 | 5/.56 | 6/- | 3/1 | 5/1 | 0/1 | 6/.60 | 3/- | 6/.77 | 5/.26 | 7/.31 | 7/.29 | 5/.18 | 7/.33 | 8/.32 | 5/.26 | 7/.30 | 6/.27 | 5/1 | 8/1 | 4/1 | 1/- | 6/- | 3/- | 0/- | 9/- | 4/- | 7/- | 7/- | 169 | 0.56 |
| bank:20633400 | 2 legs; neck, arms; INVALID | 2/.43 | 1/.84 | 0/- | 2/- | 0/.41 | 1/.79 | 2/.78 | 4/- | 0/1 | 3/1 | 0/.52 | 1/.79 | 0/- | 2/.97 | 3/.72 | 3/.47 | 3/.44 | 3/.49 | 5/.55 | 6/.50 | 3/.72 | 4/.47 | 3/.44 | 0/1 | 4/1 | 0/.58 | 1/- | 2/- | 3/- | 0/- | 8/- | 6/- | 5/- | 3/- | 83 | 0.68 |
| bank:20641319 | 2 legs; neck, tail; INVALID | 2/.77 | 3/.88 | 2/- | 5/- | 1/.74 | 1/.84 | 3/.77 | 6/- | 6/1 | 7/.00 | 1/1 | 1/.82 | 4/- | 4/.88 | 5/.75 | 6/.51 | 7/.50 | 5/.58 | 8/.59 | 7/.52 | 5/.77 | 5/.51 | 5/.49 | 3/1 | 7/.95 | 1/1 | 1/- | 4/- | 6/- | 0/- | 11/- | 8/- | 7/- | 5/- | 152 | 0.72 |
| bank:20649238 | 8 legs; tail, heavy_head | 2/.48 | 3/.43 | 4/.21 | 5/- | 0/.49 | 6/.35 | 7/.36 | 7/- | 3/1 | 4/1 | 0/1 | 7/.36 | 4/- | 6/.68 | 4/.28 | 6/.27 | 8/.27 | 4/.19 | 7/.31 | 8/.30 | 4/.27 | 7/.27 | 7/.27 | 5/1 | 6/1 | 6/1 | 1/- | 3/- | 3/- | 0/- | 6/- | 3/- | 8/- | 6/- | 160 | 0.51 |
| bank:20657157 | 8 legs | 3/.51 | 4/.53 | 5/.20 | 6/- | 0/.55 | 7/.71 | 7/.74 | 8/- | 4/1 | 5/1 | 1/1 | 7/.68 | 5/- | 7/.75 | 4/.29 | 8/.29 | 8/.29 | 5/.12 | 8/.32 | 9/.33 | 4/.29 | 8/.30 | 8/.30 | 6/1 | 8/1 | 6/1 | 1/- | 7/- | 7/- | 0/- | 9/- | 6/- | 9/- | 7/- | 197 | 0.57 |
| bank:20665076 | 6 legs; tail, heavy_head, arms | 3/.52 | 3/.61 | 6/.06 | 6/- | 0/.57 | 6/.75 | 5/.71 | 6/- | 4/1 | 6/1 | 1/1 | 5/.77 | 4/- | 6/.65 | 5/.31 | 7/.33 | 7/.30 | 5/.23 | 7/.32 | 7/.30 | 5/.31 | 7/.31 | 7/.31 | 7/1 | 8/1 | 6/1 | 1/- | 7/- | 6/- | 0/- | 9/- | 6/- | 8/- | 8/- | 184 | 0.58 |
| bank:20672995 | 4 legs; tail, lopsided, arms | 2/.31 | 7/.73 | 3/.41 | 7/- | 0/.30 | 3/.53 | 4/.58 | 6/- | 1/1 | 4/1 | 0/1 | 3/.53 | 0/- | 5/.80 | 3/.51 | 7/.30 | 6/.30 | 4/.35 | 7/.39 | 7/.33 | 3/.50 | 6/.30 | 6/.30 | 2/1 | 8/1 | 0/1 | 2/- | 3/- | 2/- | 0/- | 8/- | 8/- | 7/- | 3/- | 137 | 0.58 |
| bank:20680914 | 8 legs; heavy_head | 2/.46 | 3/.53 | 0/- | 6/- | 0/.48 | 5/.55 | 5/.58 | 7/- | 3/1 | 5/1 | 0/1 | 5/.58 | 4/- | 7/.64 | 4/.26 | 7/.29 | 7/.28 | 5/.16 | 7/.29 | 7/.34 | 4/.26 | 7/.29 | 7/.26 | 4/1 | 8/1 | 4/1 | 1/- | 7/- | 4/- | 0/- | 8/- | 6/- | 8/- | 9/- | 166 | 0.56 |
| bank:20688833 | 8 legs; neck, tail, wings | 1/.51 | 2/.42 | 4/.29 | 6/- | 0/.50 | 5/.51 | 6/.35 | 6/- | 3/1 | 4/1 | 0/1 | 4/.46 | 4/.00 | 6/.71 | 4/.29 | 5/.28 | 7/.30 | 4/.32 | 7/.33 | 7/.33 | 4/.29 | 6/.28 | 6/.30 | 4/1 | 6/1 | 6/1 | 1/- | 5/- | 2/- | 0/- | 6/- | 3/- | 8/- | 5/- | 147 | 0.52 |
| bank:20696752 | 8 legs | 3/.52 | 4/.54 | 0/- | 7/- | 0/.53 | 6/.70 | 7/.66 | 7/- | 3/1 | 5/1 | 0/1 | 6/.68 | 2/- | 7/.75 | 5/.25 | 8/.29 | 8/.26 | 5/.13 | 8/.30 | 8/.32 | 5/.24 | 8/.29 | 7/.27 | 6/1 | 8/1 | 1/1 | 1/- | 7/- | 4/- | 0/- | 10/- | 9/- | 9/- | 9/- | 183 | 0.58 |
| bank:20704671 | 8 legs; tail, lopsided | 3/.04 | 6/.20 | 1/- | 4/- | 1/.03 | 5/.31 | 6/.43 | 6/- | 2/1 | 6/1 | 1/1 | 2/.42 | 1/- | 4/.82 | 3/.26 | 5/.28 | 6/.30 | 3/.12 | 7/.30 | 6/.26 | 3/.28 | 6/.27 | 6/.28 | 7/1 | 6/1 | 3/1 | 1/- | 5/- | 4/- | 0/- | 10/- | 6/- | 6/- | 5/- | 146 | 0.48 |
| bank:20712590 | 4 legs | 2/.30 | 6/.71 | 5/.36 | 5/- | 1/.32 | 3/.39 | 4/.44 | 6/- | 1/1 | 5/1 | 3/1 | 4/.44 | 1/- | 3/.66 | 5/.52 | 5/.31 | 6/.30 | 6/.38 | 6/.37 | 7/.33 | 5/.52 | 5/.31 | 6/.30 | 6/1 | 9/1 | 2/1 | 1/- | 3/- | 3/- | 0/- | 10/- | 5/- | 7/- | 2/- | 148 | 0.56 |
| bank:20720509 | 8 legs | 3/.52 | 4/.28 | 0/- | 6/- | 0/.53 | 5/.65 | 6/.83 | 6/- | 2/1 | 5/1 | 0/1 | 5/.65 | 4/- | 6/.60 | 5/.24 | 7/.31 | 8/.25 | 5/.13 | 7/.31 | 8/.30 | 5/.25 | 7/.29 | 7/.26 | 6/1 | 7/1 | 1/1 | 1/- | 7/- | 5/- | 0/- | 10/- | 8/- | 7/- | 8/- | 171 | 0.56 |
| bank:20728428 | 6 legs; neck, lopsided, arms | 3/.32 | 1/.60 | 4/.15 | 6/- | 0/.31 | 5/.62 | 8/.47 | 7/- | 0/1 | 5/1 | 0/1 | 5/.62 | 0/- | 4/1.00 | 3/.25 | 4/.28 | 8/.26 | 5/.13 | 7/.29 | 9/.34 | 3/.26 | 5/.27 | 8/.28 | 7/1 | 8/1 | 6/1 | 1/- | 4/- | 4/- | 0/- | 7/- | 2/- | 6/- | 5/- | 150 | 0.54 |
| canon:aceitera | 2 legs | 0/.45 | 2/.97 | 0/- | 0/- | 0/.45 | 1/.89 | 2/.88 | 2/- | 0/1.00 | 1/1 | 1/.63 | 1/.89 | 1/- | 2/.91 | 1/.64 | 3/.42 | 4/.41 | 2/.75 | 3/.55 | 4/.48 | 2/.66 | 1/.42 | 1/.41 | 1/1 | 1/1 | 3/.66 | 1/- | 2/- | 4/- | 0/- | 8/- | 2/- | 1/- | 2/- | 59 | 0.70 |
| canon:aguijon | 0 legs | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 0/- | 1/- | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 1/- | 1/- | 1/.33 | 1/- | 1/- | 1/- | 0/- | 2/- | 1/- | 1/- | 2/- | 21 | 0.11 |
| canon:arponera | 0 legs | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 0/- | 1/- | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 2/- | 2/- | 1/.32 | 0/- | 1/- | 1/- | 0/- | 2/- | 1/- | 1/- | 2/- | 22 | 0.11 |
| canon:atalaya | 4 legs | 2/.43 | 2/.33 | 3/.45 | 5/- | 1/.41 | 1/.92 | 2/.90 | 4/- | 1/1 | 3/1 | 2/1 | 1/.89 | 3/.00 | 3/.94 | 2/.39 | 4/.30 | 4/.26 | 3/.27 | 4/.33 | 5/.31 | 2/.40 | 5/.24 | 5/.28 | 2/1 | 4/1 | 3/1 | 1/- | 2/- | 0/- | 0/- | 5/- | 4/- | 3/- | 3/- | 94 | 0.58 |
| canon:cierzo | 4 legs | 1/.51 | 1/.22 | 0/- | 4/- | 1/.57 | 0/.25 | 1/.25 | 2/- | 0/1 | 2/1 | 1/1 | 0/.25 | 3/.00 | 2/1.00 | 2/.39 | 1/.25 | 1/.25 | 3/.27 | 2/.33 | 3/.29 | 2/.41 | 2/.26 | 1/.25 | 3/1 | 3/1 | 3/1 | 1/- | 1/- | 2/- | 0/- | 5/- | 4/- | 2/- | 3/- | 62 | 0.51 |
| canon:globo | 0 legs | 1/- | 1/- | 1/.00 | 1/- | 1/- | 1/- | 2/- | 3/- | 2/- | 3/- | 1/.89 | 1/- | 2/- | 4/- | 2/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 5/- | 3/- | 3/.45 | 2/- | 3/- | 1/- | 1/- | 1/- | 3/- | 2/- | 3/- | 67 | 0.11 |
| canon:hondero | 2 legs | 4/.44 | 2/.33 | 3/- | 7/- | 3/.43 | 1/.33 | 2/.33 | 2/- | 2/1 | 4/1 | 3/.69 | 1/.33 | 4/- | 2/.74 | 3/.77 | 2/.49 | 2/.44 | 5/.58 | 2/.58 | 5/.50 | 3/.77 | 2/.49 | 2/.43 | 3/1 | 4/1 | 2/.75 | 1/- | 2/- | 2/- | 0/- | 9/- | 4/- | 2/- | 4/- | 99 | 0.61 |
| canon:lanudo | 4 legs | 0/.02 | 1/.12 | 0/- | 1/- | 0/.00 | 0/.23 | 2/.24 | 4/- | 0/1 | 4/1 | 0/1 | 0/.22 | 2/- | 2/.62 | 0/.53 | 1/.33 | 3/.30 | 6/.33 | 8/.38 | 6/.33 | 0/.54 | 3/.32 | 3/.29 | 2/1 | 5/1 | 4/1 | 1/- | 3/- | 7/- | 0/- | 9/- | 7/- | 3/- | 1/- | 88 | 0.49 |
| canon:odrero | 4 legs | 0/.00 | 1/.15 | 0/- | 1/- | 0/.00 | 0/.25 | 1/.29 | 3/- | 0/1 | 5/1 | 0/1 | 1/.24 | 0/- | 2/.62 | 0/.54 | 3/.32 | 2/.30 | 6/.38 | 6/.38 | 5/.33 | 1/.54 | 1/.33 | 1/.28 | 1/1 | 7/1 | 3/1 | 1/- | 1/- | 1/- | 0/- | 8/- | 6/- | 1/- | 2/- | 70 | 0.50 |
| canon:saltarroca | 4 legs | 1/.00 | 1/.66 | 0/- | 0/- | 0/.00 | 1/.63 | 1/.66 | 4/- | 0/1 | 4/1 | 0/1 | 1/.66 | 3/- | 2/.87 | 1/.48 | 4/.30 | 2/.27 | 6/.39 | 6/.38 | 8/.31 | 6/.48 | 2/.30 | 1/.26 | 3/1 | 6/1 | 3/1 | 1/- | 3/- | 3/- | 0/- | 10/- | 7/- | 3/- | 3/- | 96 | 0.57 |
| canon:tejedora | 8 legs | 3/.51 | 3/.33 | 3/- | 4/- | 3/.51 | 3/.38 | 4/.17 | 4/- | 3/1 | 5/1 | 3/1 | 3/.31 | 5/- | 4/.67 | 4/.26 | 4/.24 | 4/.23 | 5/.20 | 4/.26 | 5/.28 | 3/.26 | 4/.24 | 4/.22 | 4/1 | 6/1 | 6/1 | 2/- | 5/- | 1/- | 1/- | 1/- | 5/- | 5/- | 6/- | 129 | 0.50 |
| canon:tizon | 0 legs | 0/- | 0/- | 1/.00 | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 2/- | 0/.89 | 0/- | 1/- | 2/- | 1/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 0/.00 | 1/.00 | 1/.00 | 3/- | 2/- | 1/.42 | 1/- | 1/- | 0/- | 0/- | 1/- | 2/- | 1/- | 2/- | 28 | 0.11 |
| canon:tragarenas | 0 legs | 1/- | 1/- | 1/.00 | 3/- | 1/- | 1/- | 1/- | 2/- | 2/- | 2/- | 1/.89 | 1/- | 2/- | 3/- | 2/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 1/.00 | 2/.00 | 2/.00 | 3/- | 3/- | 2/.49 | 1/- | 2/- | 2/- | 0/- | 2/- | 2/- | 1/- | 3/- | 59 | 0.12 |
| canon:trampero | 4 legs | 1/.00 | 0/.72 | 1/- | 3/- | 1/.00 | 0/.74 | 0/.71 | 5/- | 1/1 | 7/1 | 1/1 | 0/.74 | 6/- | 4/.86 | 6/.51 | 5/.31 | 3/.28 | 7/.41 | 5/.40 | 6/.33 | 5/.51 | 3/.31 | 0/.27 | 7/1 | 7/1 | 4/1 | 1/- | 2/- | 0/- | 0/- | 0/- | 8/- | 2/- | 5/- | 106 | 0.60 |
| canon:vinagron | 4 legs | 1/.73 | 1/.64 | 0/- | 0/- | 0/.71 | 1/.69 | 1/.66 | 8/- | 0/1 | 4/1 | 0/1 | 1/.67 | 4/- | 5/.88 | 6/.51 | 4/.32 | 6/.29 | 7/.49 | 8/.39 | 8/.33 | 4/.51 | 3/.32 | 1/.28 | 5/1 | 7/1 | 2/1 | 1/- | 4/- | 4/- | 0/- | 9/- | 8/- | 3/- | 8/- | 124 | 0.66 |
| zoo:centipede | 8 legs | 1/.52 | 1/.54 | 0/- | 8/- | 0/.52 | 6/.29 | 6/.27 | 6/- | 1/1 | 4/1 | 0/1 | 6/.35 | 3/- | 6/.64 | 4/.27 | 6/.28 | 7/.27 | 5/.19 | 6/.33 | 7/.32 | 3/.25 | 4/.28 | 6/.26 | 5/1 | 8/1 | 5/1 | 1/- | 4/- | 4/- | 0/- | 8/- | 6/- | 8/- | 6/- | 151 | 0.53 |
| zoo:giant | 4 legs | 1/.38 | 1/.33 | 2/.50 | 5/- | 0/.43 | 1/.25 | 0/.21 | 1/- | 2/1 | 2/1 | 0/1 | 1/.25 | 2/.00 | 1/.88 | 1/.50 | 1/.34 | 1/.36 | 2/.57 | 2/.40 | 1/.39 | 1/.49 | 1/.34 | 1/.35 | 2/1 | 5/1 | 3/1 | 1/- | 1/- | 1/- | 0/- | 4/- | 1/- | 1/- | 2/- | 51 | 0.54 |
| zoo:hero | 4 legs | 1/.39 | 1/.22 | 3/.38 | 4/- | 0/.43 | 1/.25 | 0/.25 | 2/- | 1/1 | 2/1 | 0/1 | 1/.25 | 2/.00 | 1/1.00 | 1/.49 | 1/.30 | 1/.32 | 2/.35 | 3/.36 | 3/.34 | 1/.47 | 1/.30 | 0/.32 | 2/1 | 4/1 | 4/1 | 1/- | 1/- | 1/- | 0/- | 3/- | 1/- | 1/- | 2/- | 52 | 0.52 |
| zoo:hexapod | 6 legs | 1/.58 | 2/.61 | 0/- | 5/- | 0/.58 | 2/.62 | 6/.56 | 5/- | 2/1 | 3/1 | 0/1 | 5/.58 | 2/- | 3/.99 | 2/.26 | 4/.27 | 6/.23 | 4/.12 | 5/.27 | 7/.30 | 2/.26 | 4/.26 | 6/.27 | 6/1 | 8/1 | 5/1 | 1/- | 3/- | 2/- | 0/- | 10/- | 5/- | 5/- | 4/- | 125 | 0.58 |
| zoo:longneck | 4 legs | 0/.40 | 0/.25 | 3/.31 | 8/- | 0/.38 | 1/.25 | 0/.25 | 2/- | 0/1 | 2/1 | 0/1 | 0/.25 | 4/.00 | 1/1.00 | 0/.46 | 1/.29 | 1/.31 | 3/.32 | 3/.34 | 5/.33 | 1/.48 | 1/.29 | 3/.30 | 2/1 | 5/1 | 3/1 | 1/- | 0/- | 1/- | 0/- | 4/- | 1/- | 0/- | 1/- | 57 | 0.51 |
| zoo:mite | 2 legs | 0/.33 | 1/.86 | 0/- | 0/- | 0/.33 | 0/.88 | 1/.89 | 3/- | 0/1 | 1/1 | 0/.65 | 0/.89 | 1/- | 1/.92 | 1/.74 | 2/.48 | 2/.44 | 2/.56 | 3/.58 | 3/.49 | 1/.74 | 1/.48 | 2/.43 | 0/1 | 1/1 | 1/.67 | 1/- | 1/- | 5/- | 0/- | 6/- | 2/- | 0/- | 2/- | 44 | 0.70 |
| zoo:start0 | 4 legs | 0/.43 | 3/.69 | 0/- | 0/- | 0/.41 | 2/.62 | 2/.65 | 6/- | 0/1 | 2/1 | 0/1 | 2/.62 | 0/- | 3/.62 | 0/.47 | 3/.28 | 4/.26 | 2/.57 | 5/.38 | 5/.32 | 1/.47 | 4/.28 | 4/.26 | 3/1 | 4/1 | 3/1 | 1/- | 2/- | 6/- | 0/- | 7/- | 5/- | 3/- | 4/- | 86 | 0.61 |
| zoo:startB | 4 legs | 0/.49 | 3/.82 | 0/- | 0/- | 0/.49 | 1/.89 | 3/.78 | 4/- | 0/1 | 1/1 | 0/1 | 1/.85 | 1/- | 3/.99 | 0/.47 | 3/.30 | 6/.28 | 2/.20 | 5/.38 | 6/.31 | 0/.47 | 3/.30 | 5/.26 | 2/1 | 2/1 | 3/1 | 1/- | 1/- | 5/- | 0/- | 10/- | 4/- | 2/- | 4/- | 81 | 0.65 |
| zoo:trotter | 4 legs | 0/.46 | 2/.84 | 2/.30 | 2/- | 0/.49 | 2/.63 | 3/.60 | 4/- | 0/1 | 2/1 | 0/1 | 2/.67 | 1/- | 2/.65 | 0/.48 | 3/.30 | 2/.28 | 3/.40 | 5/.36 | 5/.30 | 0/.50 | 2/.30 | 4/.27 | 2/1 | 5/1 | 3/1 | 1/- | 2/- | 4/- | 0/- | 6/- | 2/- | 4/- | 3/- | 78 | 0.60 |

## Not covered (and why)

- **swimming**: the C stage world has no swim state (water deeper than 0.7 m blocks a body, a jump over water above 0.3 m is refused) and the rig has no water behaviour.
- **dig with the real ground interaction**: the rig's dig animation is staged (dig_probe.gd drives it with the action dictionary); C has no dig effect on the terrain here, so what is measured is the rig: the head reaching down, or a limb working the ground.
- **the steepest grade a body can take (exact)**: C does not expose a per-body climb limit; the climb courses use 85 percent of C's own formula (steer.c cp_steer_body) for the body's leg count and size, so a body that is stronger or weaker than the formula's estimate is staged slightly off its true limit.
- **shallow-water wading**: no wading state in C or in the rig: a shallow course would measure plain walking.
- **shove**: no impulse operation in the C world (debug ops: teleport, spawn, kill, heal, clock, flags, param, grant); a teleport would test the teleport.
- **death ragdoll**: A213 is not built; the course name `death` is reserved and reports not covered.
- **flight**: the stage world has no flying body; wings are generated as decoration on walkers only.
- **one-sided legs**: the rig builds legs in mirrored pairs and ignores `single` on a leg, so the generator cannot make them.
