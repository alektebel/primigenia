# movement-eval triage: final3

Pure function of `cases.json` and `bodies.json` (`python3 tools/loco/eval_triage.py final3`). 2856 cases (84 bodies); the legacy `climb` course (ramps of 40 and 50 degrees that no body climbs) is left out, see summary.md.
Rates are cases with the check broken over cases in the group. Traits come from the genome (`bodies.json`); `neck/tail/lopsided/heavy_head` exist only for generated bodies (bank/fresh). `mass_proxy` is the sum of node radii cubed (the real mass lives in C and is not exposed to the eval).

Cases with at least one broken check: **2493 of 2856 (87 %)**.

### Split by body set (the owner's three ways; (a) is what the player meets)

| set | cases | cases with a broken check | top checks (cases) |
|---|---|---|---|
| (a) player-met: the starters + the 15 canon creatures | 578 | 462 (80 %) | accel_spike 275, far_from_core 183, foot_slide 181, foot_float 141, foot_under 94, knee_flip 81 |
| (b) zoo: the 7 zoo test bodies | 238 | 192 (81 %) | accel_spike 164, foot_float 94, foot_slide 74, legs_cross 55, foot_under 50, leg_in_body 48 |
| (c) random: the seeded bank (and fresh bodies) | 2040 | 1839 (90 %) | accel_spike 1485, foot_float 1352, foot_slide 1349, leg_in_body 1211, legs_cross 864, foot_under 734 |

## accel_spike: 1924 cases (67 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 32 points | other: 913/1428 (64 %), run: 532/672 (79 %), sprint: 272/336 (81 %), walk: 207/420 (49 %) |
| body_len_m | 28 points | high: 751/952 (79 %), low: 488/952 (51 %), mid: 685/952 (72 %) |
| legs | 22 points | 0: 174/306 (57 %), 2: 152/272 (56 %), 4: 666/986 (68 %), 6: 395/510 (77 %), 8: 537/782 (69 %) |
| mass_proxy | 21 points | high: 741/952 (78 %), low: 540/952 (57 %), mid: 643/952 (68 %) |
| leg_len_m | 17 points | high: 675/850 (79 %), low: 548/850 (64 %), mid: 527/850 (62 %) |
| leg_len_over_body_h | 11 points | high: 540/850 (64 %), low: 575/850 (68 %), mid: 635/850 (75 %) |

By course: stopgo 84, fight_retreat 84, jump 83, turn180_sprint 83, fight_dodge 81, turn180_run 81, turn90_run 79, turn90_sprint 77.

Fires on the same frames as: foot_float (665 of 1924 cases, 35 %), leg_in_body (529 of 1924 cases, 27 %), foot_slide (465 of 1924 cases, 24 %), foot_under (397 of 1924 cases, 21 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `stopgo`, 15 frames, worst 48.744 (leg body).

Replay:

- `godot --path godot -- --zoo-case=bank-20570048:fight_bite`  (145 frames, first frame 16)
- `godot --path godot -- --zoo-case=bank-20554210:jump`  (113 frames, first frame 7)
- `godot --path godot -- --zoo-case=bank-20712590:flat_run`  (111 frames, first frame 9)

## foot_slide: 1604 cases (56 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 84 points | 0: 0/306 (0 %), 2: 120/272 (44 %), 4: 409/986 (41 %), 6: 416/510 (82 %), 8: 659/782 (84 %) |
| gait | 26 points | other: 727/1428 (51 %), run: 436/672 (65 %), sprint: 244/336 (73 %), walk: 197/420 (47 %) |
| body_len_m | 24 points | high: 556/952 (58 %), low: 412/952 (43 %), mid: 636/952 (67 %) |
| leg_t_mean | 19 points | high: 500/850 (59 %), low: 470/850 (55 %), mid: 634/850 (75 %) |
| neck | 16 points | False: 1013/1428 (71 %), True: 336/612 (55 %) |
| leg_len_over_body_h | 15 points | high: 454/850 (53 %), low: 571/850 (67 %), mid: 579/850 (68 %) |

By course: turn180_run 73, turn180_sprint 72, dig 67, fight_dodge 66, climb_down 64, turn180_walk 62, stopgo 62, turn90_sprint 61.

Fires on the same frames as: foot_float (1108 of 1604 cases, 69 %), leg_in_body (685 of 1604 cases, 43 %), foot_under (552 of 1604 cases, 34 %), accel_spike (465 of 1604 cases, 29 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `climb_side`, 7 frames, worst 3.887 (leg R0).

Replay:

- `godot --path godot -- --zoo-case=bank-20704671:gallop`  (600 frames, first frame 2)
- `godot --path godot -- --zoo-case=canon-tejedora:gallop`  (519 frames, first frame 1)
- `godot --path godot -- --zoo-case=bank-20577967:flat_run`  (444 frames, first frame 1)

## foot_float: 1587 cases (56 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 87 points | 0: 0/306 (0 %), 2: 159/272 (58 %), 4: 318/986 (32 %), 6: 431/510 (85 %), 8: 679/782 (87 %) |
| body_len_m | 26 points | high: 528/952 (55 %), low: 408/952 (43 %), mid: 651/952 (68 %) |
| leg_t_mean | 20 points | high: 472/850 (56 %), low: 475/850 (56 %), mid: 640/850 (75 %) |
| gait | 18 points | other: 705/1428 (49 %), run: 440/672 (65 %), sprint: 228/336 (68 %), walk: 214/420 (51 %) |
| leg_len_over_body_h | 18 points | high: 449/850 (53 %), low: 598/850 (70 %), mid: 540/850 (64 %) |
| neck | 14 points | False: 1006/1428 (70 %), True: 346/612 (57 %) |

By course: turn180_run 66, turn180_sprint 64, climb_down 61, fight_dodge 61, gallop 61, zigzag_run 59, turn180_walk 59, fight_flee 58.

Fires on the same frames as: foot_slide (1108 of 1587 cases, 70 %), leg_in_body (826 of 1587 cases, 52 %), accel_spike (665 of 1587 cases, 42 %), foot_under (561 of 1587 cases, 35 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `gallop`, 147 frames, worst 0.134 (leg L0).

Replay:

- `godot --path godot -- --zoo-case=bank-20316640:gallop`  (560 frames, first frame 2)
- `godot --path godot -- --zoo-case=canon-tejedora:flat_run`  (504 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20443344:walk`  (471 frames, first frame 15)

## leg_in_body: 1322 cases (46 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 62 points | 0: 0/306 (0 %), 2: 97/272 (36 %), 4: 461/986 (47 %), 6: 316/510 (62 %), 8: 448/782 (57 %) |
| leg_len_over_body_h | 57 points | high: 171/850 (20 %), low: 657/850 (77 %), mid: 494/850 (58 %) |
| leg_len_m | 43 points | high: 266/850 (31 %), low: 628/850 (74 %), mid: 428/850 (50 %) |
| body_len_m | 32 points | high: 351/952 (37 %), low: 332/952 (35 %), mid: 639/952 (67 %) |
| gait | 31 points | other: 558/1428 (39 %), run: 375/672 (56 %), sprint: 231/336 (69 %), walk: 158/420 (38 %) |
| mass_proxy | 26 points | high: 316/952 (33 %), low: 441/952 (46 %), mid: 565/952 (59 %) |

By course: turn180_sprint 64, fight_dodge 60, turn180_run 60, zigzag_sprint 59, turn90_sprint 59, climb_down 57, stopgo 56, turn90_run 54.

Fires on the same frames as: foot_float (826 of 1322 cases, 62 %), foot_slide (685 of 1322 cases, 52 %), foot_under (564 of 1322 cases, 43 %), accel_spike (529 of 1322 cases, 40 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `fight_dodge`, 11 frames, worst 0.199 (leg R0).

Replay:

- `godot --path godot -- --zoo-case=bank-20641319:turn`  (843 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20435425:turn`  (706 frames, first frame 5)
- `godot --path godot -- --zoo-case=bank-20490858:gallop`  (535 frames, first frame 0)

## legs_cross: 997 cases (35 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 45 points | 0: 0/306 (0 %), 2: 69/272 (25 %), 4: 381/986 (39 %), 6: 195/510 (38 %), 8: 352/782 (45 %) |
| leg_len_over_body_h | 27 points | high: 204/850 (24 %), low: 431/850 (51 %), mid: 362/850 (43 %) |
| body_len_m | 24 points | high: 330/952 (35 %), low: 221/952 (23 %), mid: 446/952 (47 %) |
| gait | 22 points | other: 452/1428 (32 %), run: 203/672 (30 %), sprint: 124/336 (37 %), walk: 218/420 (52 %) |
| invalid | 16 points | False: 879/2618 (34 %), True: 118/238 (50 %) |
| leg_len_m | 14 points | high: 276/850 (32 %), low: 397/850 (47 %), mid: 324/850 (38 %) |

By course: fight_dodge 73, turn180_walk 70, climb_down 69, slope_down 67, turn180_run 65, turn180_sprint 61, steps 60, zigzag_walk 56.

Fires on the same frames as: foot_float (531 of 997 cases, 53 %), leg_in_body (479 of 997 cases, 48 %), accel_spike (391 of 997 cases, 39 %), foot_slide (368 of 997 cases, 37 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `fight_dodge`, 18 frames, worst 0.394 (leg L0).

Replay:

- `godot --path godot -- --zoo-case=bank-20443344:gallop`  (694 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20554210:gallop`  (660 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20316640:gallop`  (634 frames, first frame 0)

## foot_under: 878 cases (31 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 57 points | other: 399/1428 (28 %), run: 266/672 (40 %), sprint: 202/336 (60 %), walk: 11/420 (3 %) |
| legs | 49 points | 0: 0/306 (0 %), 2: 34/272 (12 %), 4: 249/986 (25 %), 6: 211/510 (41 %), 8: 384/782 (49 %) |
| leg_len_over_body_h | 16 points | high: 221/850 (26 %), low: 361/850 (42 %), mid: 296/850 (35 %) |
| leg_t_mean | 16 points | high: 272/850 (32 %), low: 236/850 (28 %), mid: 370/850 (44 %) |
| body_len_m | 15 points | high: 279/952 (29 %), low: 228/952 (24 %), mid: 371/952 (39 %) |
| leg_len_m | 12 points | high: 239/850 (28 %), low: 343/850 (40 %), mid: 296/850 (35 %) |

By course: climb_up 59, turn180_sprint 56, climb_down 53, zigzag_sprint 51, climb_side 50, turn90_sprint 50, steps 50, stopgo 47.

Fires on the same frames as: leg_in_body (564 of 878 cases, 64 %), foot_float (561 of 878 cases, 64 %), foot_slide (552 of 878 cases, 63 %), knee_flip (524 of 878 cases, 60 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `climb_side`, 10 frames, worst 0.027 (leg L0).

Replay:

- `godot --path godot -- --zoo-case=bank-20482939:flat_run`  (417 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20538372:climb_up`  (395 frames, first frame 55)
- `godot --path godot -- --zoo-case=bank-20593805:climb_up`  (394 frames, first frame 56)

## knee_flip: 714 cases (25 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 49 points | other: 292/1428 (20 %), run: 224/672 (33 %), sprint: 179/336 (53 %), walk: 19/420 (5 %) |
| legs | 39 points | 0: 0/306 (0 %), 2: 28/272 (10 %), 4: 213/986 (22 %), 6: 166/510 (33 %), 8: 307/782 (39 %) |
| leg_len_m | 32 points | high: 87/850 (10 %), low: 360/850 (42 %), mid: 267/850 (31 %) |
| leg_len_over_body_h | 32 points | high: 107/850 (13 %), low: 375/850 (44 %), mid: 232/850 (27 %) |
| mass_proxy | 20 points | high: 131/952 (14 %), low: 261/952 (27 %), mid: 322/952 (34 %) |
| body_len_m | 19 points | high: 154/952 (16 %), low: 222/952 (23 %), mid: 338/952 (36 %) |

By course: climb_down 53, turn180_sprint 50, turn90_sprint 45, zigzag_sprint 42, flat_run 42, turn180_run 37, fight_dodge 37, stopgo 35.

Fires on the same frames as: foot_under (524 of 714 cases, 73 %), leg_in_body (485 of 714 cases, 68 %), foot_float (483 of 714 cases, 68 %), foot_slide (417 of 714 cases, 58 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `fight_dodge`, 3 frames, worst 1.0 (leg L0).

Replay:

- `godot --path godot -- --zoo-case=bank-20696752:rough`  (459 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20720509:rough`  (431 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20482939:rough`  (417 frames, first frame 0)

## far_from_core: 290 cases (10 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| body_len_m | 18 points | high: 20/952 (2 %), low: 195/952 (20 %), mid: 75/952 (8 %) |
| leg_len_over_body_h | 18 points | high: 193/850 (23 %), low: 39/850 (5 %), mid: 51/850 (6 %) |
| legs | 17 points | 0: 7/306 (2 %), 2: 11/272 (4 %), 4: 192/986 (19 %), 6: 30/510 (6 %), 8: 50/782 (6 %) |
| leg_t_mean | 13 points | high: 53/850 (6 %), low: 161/850 (19 %), mid: 69/850 (8 %) |
| leg_len_m | 10 points | high: 108/850 (13 %), low: 44/850 (5 %), mid: 131/850 (15 %) |
| mass_proxy | 7 points | high: 57/952 (6 %), low: 108/952 (11 %), mid: 125/952 (13 %) |

By course: climb_down 44, climb_up 37, turn180_sprint 16, turn180_run 13, turn90_sprint 12, stopgo 11, fight_retreat 11, befriend_approach 10.

Fires on the same frames as: accel_spike (104 of 290 cases, 36 %), foot_under (102 of 290 cases, 35 %), leg_in_body (92 of 290 cases, 32 %), knee_flip (91 of 290 cases, 31 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `climb_up`, 365 frames, worst 0.472 (leg body).

Replay:

- `godot --path godot -- --zoo-case=canon-tejedora:climb_down`  (379 frames, first frame 5)
- `godot --path godot -- --zoo-case=canon-globo:climb_up`  (365 frames, first frame 85)
- `godot --path godot -- --zoo-case=canon-cierzo:climb_down`  (347 frames, first frame 23)

## overstretch: 227 cases (8 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 22 points | other: 49/1428 (3 %), run: 97/672 (14 %), sprint: 78/336 (23 %), walk: 3/420 (1 %) |
| mass_proxy | 21 points | high: 206/952 (22 %), low: 8/952 (1 %), mid: 13/952 (1 %) |
| leg_len_m | 19 points | high: 165/850 (19 %), low: 0/850 (0 %), mid: 62/850 (7 %) |
| body_len_m | 18 points | high: 180/952 (19 %), low: 11/952 (1 %), mid: 36/952 (4 %) |
| legs | 14 points | 0: 0/306 (0 %), 2: 8/272 (3 %), 4: 38/986 (4 %), 6: 73/510 (14 %), 8: 108/782 (14 %) |
| leg_len_over_body_h | 10 points | high: 89/850 (10 %), low: 25/850 (3 %), mid: 113/850 (13 %) |

By course: zigzag_sprint 20, turn90_sprint 20, turn180_sprint 20, stopgo 18, flat_run 18, turn180_run 16, zigzag_run 15, rough 14.

Fires on the same frames as: foot_float (165 of 227 cases, 73 %), accel_spike (138 of 227 cases, 61 %), foot_under (136 of 227 cases, 60 %), leg_in_body (97 of 227 cases, 43 %).

Smallest body that shows it: `canon:hondero` (2 legs; 2 legs, body 1.15 m long) on `slope_down`, 16 frames, worst 1.179 (leg R0).

Replay:

- `godot --path godot -- --zoo-case=bank-20688833:turn90_sprint`  (129 frames, first frame 3)
- `godot --path godot -- --zoo-case=bank-20372073:turn180_sprint`  (97 frames, first frame 6)
- `godot --path godot -- --zoo-case=bank-20356235:turn90_sprint`  (95 frames, first frame 5)

## body_in_terrain: 185 cases (6 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 15 points | other: 106/1428 (7 %), run: 30/672 (4 %), sprint: 49/336 (15 %), walk: 0/420 (0 %) |
| leg_len_over_body_h | 12 points | high: 14/850 (2 %), low: 112/850 (13 %), mid: 38/850 (4 %) |
| leg_len_m | 10 points | high: 13/850 (2 %), low: 101/850 (12 %), mid: 50/850 (6 %) |
| invalid | 7 points | False: 155/2618 (6 %), True: 30/238 (13 %) |
| legs | 6 points | 0: 21/306 (7 %), 2: 28/272 (10 %), 4: 47/986 (5 %), 6: 29/510 (6 %), 8: 60/782 (8 %) |
| heavy_head | 5 points | False: 147/1734 (8 %), True: 12/306 (4 %) |

By course: climb_up 41, climb_down 22, turn180_sprint 15, flat_run 12, turn90_sprint 11, zigzag_sprint 11, steps 10, climb_side 8.

Fires on the same frames as: foot_under (145 of 185 cases, 78 %), knee_flip (98 of 185 cases, 53 %), foot_float (81 of 185 cases, 44 %), foot_slide (77 of 185 cases, 42 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `fight_bite`, 109 frames, worst 0.035 (leg body).

Replay:

- `godot --path godot -- --zoo-case=canon-tragarenas:climb_up`  (446 frames, first frame 4)
- `godot --path godot -- --zoo-case=bank-20467101:climb_down`  (179 frames, first frame 103)
- `godot --path godot -- --zoo-case=bank-20665076:climb_down`  (179 frames, first frame 77)

## fight_slide: 165 cases (6 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 12 points | 0: 0/306 (0 %), 2: 8/272 (3 %), 4: 15/986 (2 %), 6: 47/510 (9 %), 8: 95/782 (12 %) |
| gait | 12 points | other: 165/1428 (12 %), run: 0/672 (0 %), sprint: 0/336 (0 %), walk: 0/420 (0 %) |
| leg_len_over_body_h | 7 points | high: 23/850 (3 %), low: 81/850 (10 %), mid: 61/850 (7 %) |
| leg_len_m | 6 points | high: 32/850 (4 %), low: 81/850 (10 %), mid: 52/850 (6 %) |
| neck | 4 points | False: 122/1428 (9 %), True: 28/612 (5 %) |
| leg_t_mean | 4 points | high: 43/850 (5 %), low: 46/850 (5 %), mid: 76/850 (9 %) |

By course: fight_dodge 39, fight_flee 38, befriend_approach 31, fight_retreat 28, fight_approach 21, fight_bite 8.

Fires on the same frames as: foot_float (132 of 165 cases, 80 %), accel_spike (85 of 165 cases, 52 %), leg_in_body (72 of 165 cases, 44 %), foot_slide (70 of 165 cases, 42 %).

Smallest body that shows it: `canon:hondero` (2 legs; 2 legs, body 1.15 m long) on `fight_dodge`, 5 frames, worst 32.551 (leg R0).

Replay:

- `godot --path godot -- --zoo-case=bank-20577967:fight_dodge`  (29 frames, first frame 3)
- `godot --path godot -- --zoo-case=bank-20522534:fight_flee`  (25 frames, first frame 1)
- `godot --path godot -- --zoo-case=bank-20316640:fight_dodge`  (22 frames, first frame 67)

## hover: 148 cases (5 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 35 points | 0: 108/306 (35 %), 2: 7/272 (3 %), 4: 33/986 (3 %), 6: 0/510 (0 %), 8: 0/782 (0 %) |
| mass_proxy | 10 points | high: 103/952 (11 %), low: 36/952 (4 %), mid: 9/952 (1 %) |
| heavy_head | 9 points | False: 34/1734 (2 %), True: 34/306 (11 %) |
| neck | 7 points | False: 17/1428 (1 %), True: 51/612 (8 %) |
| body_len_m | 6 points | high: 74/952 (8 %), low: 56/952 (6 %), mid: 18/952 (2 %) |
| tail | 3 points | False: 21/1088 (2 %), True: 47/952 (5 %) |

By course: fight_dodge 11, fight_approach 8, turn90_sprint 7, jump 7, slope_down 7, climb_down 6, drop 6, fight_bite 6.

Fires on the same frames as: accel_spike (44 of 148 cases, 30 %), far_from_core (5 of 148 cases, 3 %), leg_in_body (4 of 148 cases, 3 %), foot_under (4 of 148 cases, 3 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `turn`, 1260 frames, worst 4.011 (leg body).

Replay:

- `godot --path godot -- --zoo-case=canon-globo:turn`  (1260 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20514615:turn`  (1103 frames, first frame 0)
- `godot --path godot -- --zoo-case=canon-tragarenas:gallop`  (455 frames, first frame 5)

## face_foe: 138 cases (5 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 10 points | other: 138/1428 (10 %), run: 0/672 (0 %), sprint: 0/336 (0 %), walk: 0/420 (0 %) |
| mass_proxy | 2 points | high: 35/952 (4 %), low: 53/952 (6 %), mid: 50/952 (5 %) |
| body_len_m | 2 points | high: 35/952 (4 %), low: 52/952 (5 %), mid: 51/952 (5 %) |
| leg_len_m | 2 points | high: 34/850 (4 %), low: 47/850 (6 %), mid: 44/850 (5 %) |
| legs | 1 points | 0: 13/306 (4 %), 2: 15/272 (6 %), 4: 48/986 (5 %), 6: 27/510 (5 %), 8: 35/782 (4 %) |
| leg_len_over_body_h | 1 points | high: 39/850 (5 %), low: 45/850 (5 %), mid: 41/850 (5 %) |

By course: befriend_approach 84, fight_dodge 54.

Fires on the same frames as: accel_spike (63 of 138 cases, 46 %), legs_cross (48 of 138 cases, 35 %), leg_in_body (28 of 138 cases, 20 %), foot_slide (24 of 138 cases, 17 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `befriend_approach`, 147 frames, worst 53.01 (leg body).

Replay:

- `godot --path godot -- --zoo-case=canon-vinagron:befriend_approach`  (171 frames, first frame 309)
- `godot --path godot -- --zoo-case=canon-aceitera:befriend_approach`  (168 frames, first frame 312)
- `godot --path godot -- --zoo-case=canon-arponera:befriend_approach`  (168 frames, first frame 312)

## windup_plant: 101 cases (4 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| gait | 7 points | other: 101/1428 (7 %), run: 0/672 (0 %), sprint: 0/336 (0 %), walk: 0/420 (0 %) |
| legs | 7 points | 0: 0/306 (0 %), 2: 18/272 (7 %), 4: 43/986 (4 %), 6: 10/510 (2 %), 8: 30/782 (4 %) |
| mass_proxy | 7 points | high: 2/952 (0 %), low: 64/952 (7 %), mid: 35/952 (4 %) |
| leg_len_m | 6 points | high: 4/850 (0 %), low: 59/850 (7 %), mid: 38/850 (4 %) |
| body_len_m | 6 points | high: 0/952 (0 %), low: 61/952 (6 %), mid: 40/952 (4 %) |
| leg_len_over_body_h | 4 points | high: 33/850 (4 %), low: 50/850 (6 %), mid: 18/850 (2 %) |

By course: fight_dodge 35, fight_retreat 35, fight_bite 31.

Fires on the same frames as: foot_float (47 of 101 cases, 47 %), accel_spike (37 of 101 cases, 37 %), foot_slide (29 of 101 cases, 29 %), leg_in_body (29 of 101 cases, 29 %).

Smallest body that shows it: `canon:aceitera` (2 legs; 2 legs, body 0.99 m long) on `fight_bite`, 9 frames, worst 1.0 (leg L0).

Replay:

- `godot --path godot -- --zoo-case=canon-lanudo:fight_dodge`  (39 frames, first frame 3)
- `godot --path godot -- --zoo-case=canon-saltarroca:fight_dodge`  (28 frames, first frame 15)
- `godot --path godot -- --zoo-case=canon-odrero:fight_dodge`  (22 frames, first frame 15)

## dig_no_reach: 16 cases (1 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 3 points | 0: 8/306 (3 %), 2: 8/272 (3 %), 4: 0/986 (0 %), 6: 0/510 (0 %), 8: 0/782 (0 %) |
| invalid | 2 points | False: 11/2618 (0 %), True: 5/238 (2 %) |
| gait | 1 points | other: 16/1428 (1 %), run: 0/672 (0 %), sprint: 0/336 (0 %), walk: 0/420 (0 %) |
| body_len_m | 1 points | high: 6/952 (1 %), low: 9/952 (1 %), mid: 1/952 (0 %) |
| mass_proxy | 1 points | high: 6/952 (1 %), low: 9/952 (1 %), mid: 1/952 (0 %) |
| leg_t_mean | 1 points | high: 1/850 (0 %), low: 7/850 (1 %), mid: 0/850 (0 %) |

By course: dig 16.

Fires on the same frames as: body_in_terrain (1 of 16 cases, 6 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `dig`, 150 frames, worst 8.805 (leg body).

Replay:

- `godot --path godot -- --zoo-case=bank-20277045:dig`  (150 frames, first frame 15)
- `godot --path godot -- --zoo-case=bank-20348316:dig`  (150 frames, first frame 15)
- `godot --path godot -- --zoo-case=bank-20419587:dig`  (150 frames, first frame 15)

## stalled: 15 cases (1 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| legs | 3 points | 0: 8/306 (3 %), 2: 0/272 (0 %), 4: 7/986 (1 %), 6: 0/510 (0 %), 8: 0/782 (0 %) |
| mass_proxy | 1 points | high: 13/952 (1 %), low: 2/952 (0 %), mid: 0/952 (0 %) |
| body_len_m | 1 points | high: 11/952 (1 %), low: 3/952 (0 %), mid: 1/952 (0 %) |
| gait | 1 points | other: 15/1428 (1 %), run: 0/672 (0 %), sprint: 0/336 (0 %), walk: 0/420 (0 %) |
| leg_len_m | 1 points | high: 7/850 (1 %), low: 0/850 (0 %), mid: 0/850 (0 %) |
| neck | 1 points | False: 4/1428 (0 %), True: 6/612 (1 %) |

By course: climb_up 7, climb_down 3, climb_side 3, fight_retreat 2.

Fires on the same frames as: accel_spike (13 of 15 cases, 87 %), foot_under (6 of 15 cases, 40 %), legs_cross (6 of 15 cases, 40 %), hover (4 of 15 cases, 27 %).

Smallest body that shows it: `canon:globo` (0 legs; 0 legs, body 0.00 m long) on `climb_up`, 171 frames, worst 0.38 (leg body).

Replay:

- `godot --path godot -- --zoo-case=bank-20403749:climb_side`  (360 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20538372:climb_side`  (360 frames, first frame 0)
- `godot --path godot -- --zoo-case=bank-20593805:climb_side`  (360 frames, first frame 0)

## dig_still: 2 cases (0 %)

Traits that predict it (spread of the rate between the highest and lowest group, groups of 25 or more cases):

| trait | spread | groups: cases with it / cases (rate) |
|---|---|---|
| lopsided | 0 points | False: 1/1734 (0 %), True: 1/306 (0 %) |
| heavy_head | 0 points | False: 1/1734 (0 %), True: 1/306 (0 %) |
| leg_len_over_body_h | 0 points | high: 0/850 (0 %), low: 2/850 (0 %), mid: 0/850 (0 %) |
| leg_len_m | 0 points | high: 0/850 (0 %), low: 2/850 (0 %), mid: 0/850 (0 %) |
| leg_t_mean | 0 points | high: 2/850 (0 %), low: 0/850 (0 %), mid: 0/850 (0 %) |
| tail | 0 points | False: 0/1088 (0 %), True: 2/952 (0 %) |

By course: dig 2.

Fires on the same frames as: foot_slide (2 of 2 cases, 100 %).

Smallest body that shows it: `bank:20435425` (4 legs; tail, heavy_head; 4 legs, body 2.81 m long) on `dig`, 150 frames, worst 0.012 (leg body).

Replay:

- `godot --path godot -- --zoo-case=bank-20435425:dig`  (150 frames, first frame 15)
- `godot --path godot -- --zoo-case=bank-20672995:dig`  (150 frames, first frame 15)

## Root-cause candidates (hypotheses, not verdicts)

Each candidate names the checks it would remove and the cases it matches. `cases fully cleared` = matching cases whose every broken check is one the candidate addresses; `cases improved` = matching cases that would lose at least one broken check. Candidates overlap: the numbers are not additive.

| rank | candidate | cases fully cleared | cases improved | of which set (a): cleared / improved | checks |
|---|---|---|---|---|---|
| 1 | H5 legless bodies have no ground model | 194 | 216 | 110 / 122 | hover, accel_spike, body_in_terrain, far_from_core |
| 2 | H1 many-legged stance logic (6 and 8 legs) | 147 | 1171 | 4 / 34 | foot_float, foot_slide, legs_cross, leg_in_body, knee_flip, overstretch |
| 3 | H4 start-up from rest | 69 | 829 | 13 / 65 | accel_spike |
| 4 | H8 leg geometry inside the body | 34 | 1322 | 0 / 63 | leg_in_body |
| 5 | H2 turning: yaw change moves feet across the body | 16 | 817 | 14 / 117 | legs_cross, foot_slide, far_from_core, foot_under |
| 6 | H6 the visible body lags the C position in fast and climbing moves | 9 | 290 | 9 / 183 | far_from_core |
| 7 | H3 slopes: the sole is not aligned with the ground | 4 | 187 | 1 / 41 | foot_under, body_in_terrain |
| 8 | H7 fight stance: not facing the foe, feet moving in the wind-up | 3 | 286 | 2 / 51 | face_foe, windup_plant, fight_slide |
| 9 | H9 knee flip at speed | 0 | 112 | 0 / 26 | knee_flip |

1. **H5 legless bodies have no ground model** (hypothesis): a body with no legs hovers over the ground (the new hover check) and its root spikes: the rig floats it instead of laying it on the ground.
2. **H1 many-legged stance logic (6 and 8 legs)** (hypothesis): feet of 6- and 8-legged bodies are reported in stance while off the ground or moving: foot_float and foot_slide are 80-90 % on those bodies against 30-45 % on 4 legs, and they fire together. The suspect is how the controller schedules swing and stance for more than four legs, or how its contact flag is built for them.
3. **H4 start-up from rest** (hypothesis): accel_spike with its first frame in the first second (the body starts or the order changes): the root jumps when the gait starts.
4. **H8 leg geometry inside the body** (hypothesis): leg_in_body: knees and feet inside the body radius on short, thick bodies and on bodies whose legs attach inside the hull.
5. **H2 turning: yaw change moves feet across the body** (hypothesis): legs_cross, foot_slide and far_from_core pile up on the 90 and 180 degree turns, the zigzags and the dodge, at every speed: the root turns faster than the feet are re-placed.
6. **H6 the visible body lags the C position in fast and climbing moves** (hypothesis): far_from_core: the rig's smoothing keeps the body more than a quarter of its length from where C says it is, on sprints, climbs and retreats.
7. **H3 slopes: the sole is not aligned with the ground** (hypothesis): foot_under (2-4 cm, steady for the whole climb) on climb_up, climb_down, climb_side and the slope courses: the foot pitch or the sole offset does not follow the ground grade.
8. **H7 fight stance: not facing the foe, feet moving in the wind-up** (hypothesis): face_foe, windup_plant and fight_slide on the fight and befriend courses: the rig's body does not turn to the foe fast enough and does not freeze its feet in the wind-up (the body-first work of A215 is what should change this).
9. **H9 knee flip at speed** (hypothesis): knee_flip in stance on run and sprint courses on 4-legged bodies: the knee solver flips when the leg reaches full extension.
