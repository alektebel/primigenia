# Movement eval summary

label `baseline-1b20465e`, commit `1b20465e`, 82 bodies x 15 courses = 1230 cases (0 with an error or not covered)

wall time 396 s on 3 shards

## Totals

- cases with at least one broken check: **968 of 1230** (79 %)
- mean plausibility over all cases: **0.666**

### Broken checks (cases broken, by check and course)

| check | total | walk | gallop | turn | climb | steps | flat_walk | flat_trot | flat_run | stopgo | slope_up | slope_down | cross_slope | rough | drop | jump |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| foot_under | 326 | . | 8 | . | 47 | 50 | . | 28 | 45 | 47 | 3 | 6 | . | 29 | 25 | 38 |
| foot_float | 660 | 44 | 59 | 42 | 58 | 57 | 7 | 45 | 49 | 55 | 36 | 58 | 13 | 47 | 44 | 46 |
| foot_slide | 621 | 32 | 53 | 46 | 66 | 58 | 5 | 42 | 51 | 60 | 28 | 55 | 6 | 42 | 33 | 44 |
| knee_flip | 276 | 2 | 9 | 3 | 44 | 27 | 1 | 27 | 42 | 35 | 3 | 14 | 3 | 34 | 5 | 27 |
| overstretch | 96 | 1 | . | 1 | 11 | 1 | 1 | 10 | 18 | 18 | 3 | 1 | 1 | 14 | 4 | 12 |
| legs_cross | 345 | 37 | 39 | 48 | 65 | 60 | . | . | . | 14 | 5 | 65 | . | . | 6 | 6 |
| leg_in_body | 529 | 28 | 35 | 37 | 61 | 49 | 7 | 33 | 49 | 55 | 19 | 46 | 8 | 36 | 19 | 47 |
| body_in_terrain | 76 | . | 1 | . | 33 | 10 | . | 2 | 12 | 8 | . | 2 | . | 2 | 1 | 5 |
| accel_spike | 727 | 21 | 43 | 46 | 71 | 58 | 8 | 42 | 45 | 82 | 46 | 65 | 6 | 46 | 67 | 81 |
| stalled | 0 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . |
| far_from_core | 81 | 2 | 1 | 3 | 20 | 7 | 1 | 1 | 6 | 9 | 3 | 9 | 2 | . | 8 | 9 |
| nan | 0 | . | . | . | . | . | . | . | . | . | . | . | . | . | . | . |
| (cases) | 1230 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 | 82 |

### Mean plausibility by course and by body set

| course | all | bank | canon | zoo | scored cases |
|---|---|---|---|---|---|
| walk | 0.427 | 0.446 | 0.310 | 0.436 | 73 |
| gallop | 0.501 | 0.508 | 0.449 | 0.520 | 73 |
| turn | 0.281 | 0.288 | 0.112 | 0.370 | 50 |
| climb | 0.990 | 0.987 | 1.000 | 1.000 | 73 |
| steps | - | - | - | - | 0 |
| flat_walk | 0.441 | 0.464 | 0.309 | 0.453 | 73 |
| flat_trot | 0.539 | 0.551 | 0.530 | 0.454 | 73 |
| flat_run | 0.526 | 0.540 | 0.510 | 0.432 | 73 |
| stopgo | - | - | - | - | 0 |
| slope_up | 1.000 | 1.000 | 1.000 | 1.000 | 73 |
| slope_down | 0.984 | 0.980 | 1.000 | 1.000 | 73 |
| cross_slope | 0.954 | 0.963 | 0.917 | 0.950 | 82 |
| rough | 0.535 | 0.546 | 0.521 | 0.462 | 73 |
| drop | 0.074 | 0.101 | 0.000 | 0.000 | 19 |
| jump | 0.818 | 0.812 | 0.811 | 0.869 | 73 |

### Plausible checks (mean score where the check applied)

| check | cases scored | mean score | share at 1.0 | share under 0.5 |
|---|---|---|---|---|
| bob_roll | 412 | 0.804 | 53 % | 4 % |
| com_support | 128 | 0.623 | 27 % | 30 % |
| cross_tilt | 82 | 0.954 | 80 % | 1 % |
| flight_gallop | 141 | 0.608 | 60 % | 40 % |
| gait_froude | 438 | 0.376 | 0 % | 56 % |
| jump_beats | 92 | 0.664 | 1 % | 20 % |
| slope_tilt | 219 | 0.991 | 96 % | 0 % |
| stride_scaling | 438 | 0.253 | 0 % | 73 % |
| turn_lean | 50 | 0.281 | 0 % | 90 % |

### Set-level checks (need several bodies)

- **stop time grows with size**: rank correlation of stop time with hip height over 73 bodies: +0.71 (want above +0.3; Froude scaling says time grows as sqrt(height)) (score 1.00)
- **start time grows with size**: rank correlation of start time with hip height over 73 bodies: +0.71 (score 1.00)
- **no extra crouch on a slope**: 199 of 219 (body, slope course) pairs keep the leg extension within 0.05 of flat walking (score 0.91)

## The 10 worst cases (at most 3 per course)

Ranked by severity (each broken check counts up to 1, full weight when it shows in 5 % of the frames) + (1 - plausibility). Contact sheets are made by `make godot-motion-eval-full` (software GL) into `sheets/`.

| # | body | course | broken | plausibility | sheet |
|---|---|---|---|---|---|
| 1 | bank:20554210 | climb | foot_under (565), foot_float (215), foot_slide (73), knee_flip (267), overstretch (46), legs_cross (94), leg_in_body (80), body_in_terrain (138), accel_spike (51), far_from_core (3) | 0.88 | sheets/01_bank-20554210_climb.jpg |
| 2 | bank:20387911 | climb | foot_under (307), foot_float (144), foot_slide (32), knee_flip (168), overstretch (34), legs_cross (25), leg_in_body (62), body_in_terrain (236), accel_spike (30), far_from_core (8) | 1.00 | sheets/02_bank-20387911_climb.jpg |
| 3 | bank:20372073 | climb | foot_under (251), foot_float (158), foot_slide (45), knee_flip (219), overstretch (30), legs_cross (77), leg_in_body (101), body_in_terrain (223), accel_spike (20) | 1.00 | sheets/03_bank-20372073_climb.jpg |
| 4 | bank:20728428 | flat_run | foot_under (193), foot_float (161), foot_slide (145), knee_flip (77), overstretch (15), leg_in_body (47), body_in_terrain (49), accel_spike (63) | 0.47 | sheets/04_bank-20728428_flat_run.jpg |
| 5 | bank:20316640 | stopgo | foot_under (10), foot_float (300), foot_slide (122), knee_flip (86), legs_cross (200), leg_in_body (95), accel_spike (76), far_from_core (31) | - | sheets/05_bank-20316640_stopgo.jpg |
| 6 | bank:20554210 | flat_trot | foot_under (68), foot_float (198), foot_slide (58), knee_flip (30), overstretch (24), leg_in_body (50), accel_spike (94) | 0.43 | sheets/06_bank-20554210_flat_trot.jpg |
| 7 | bank:20506696 | flat_run | foot_under (74), foot_float (185), foot_slide (129), knee_flip (14), overstretch (53), leg_in_body (22), accel_spike (53) | 0.38 | sheets/07_bank-20506696_flat_run.jpg |
| 8 | bank:20316640 | jump | foot_under (69), foot_float (244), foot_slide (172), knee_flip (102), legs_cross (70), leg_in_body (174), accel_spike (26), far_from_core (7) | 0.65 | sheets/08_bank-20316640_jump.jpg |
| 9 | bank:20554210 | rough | foot_under (65), foot_float (187), foot_slide (51), knee_flip (47), overstretch (18), leg_in_body (63), accel_spike (92) | 0.42 | sheets/09_bank-20554210_rough.jpg |
| 10 | bank:20554210 | flat_run | foot_under (156), foot_float (212), foot_slide (174), knee_flip (53), overstretch (76), leg_in_body (71), accel_spike (46) | 0.61 | sheets/10_bank-20554210_flat_run.jpg |

### Worst case of each course (no sheet; replay with `tools/loco/motion_eval.py case <body> <course>`)

- walk: bank:20419587 (severity 5.5, broken 6, plausibility 0.33)
- gallop: bank:20482939 (severity 7.1, broken 7, plausibility 0.37)
- turn: bank:20419587 (severity 4.4, broken 5, plausibility -)
- climb: bank:20554210 (severity 9.2, broken 10, plausibility 0.88)
- steps: bank:20546291 (severity 6.5, broken 8, plausibility -)
- flat_walk: bank:20419587 (severity 4.6, broken 5, plausibility 0.33)
- flat_trot: bank:20554210 (severity 7.6, broken 7, plausibility 0.43)
- flat_run: bank:20728428 (severity 8.2, broken 8, plausibility 0.47)
- stopgo: bank:20316640 (severity 7.6, broken 8, plausibility -)
- slope_up: bank:20419587 (severity 3.9, broken 4, plausibility 1.00)
- slope_down: bank:20419587 (severity 4.4, broken 6, plausibility 0.96)
- cross_slope: bank:20419587 (severity 4.1, broken 4, plausibility 0.39)
- rough: bank:20554210 (severity 7.4, broken 7, plausibility 0.42)
- drop: canon:tejedora (severity 4.6, broken 5, plausibility -)
- jump: bank:20316640 (severity 7.4, broken 8, plausibility 0.65)

## Body x course (broken checks / plausibility)

Cell: `n/p` = number of broken checks / plausibility 0-1 (`-` = no scored check applied, blank = not run).

| body | what | walk | gallop | turn | climb | steps | flat_walk | flat_trot | flat_run | stopgo | slope_up | slope_down | cross_slope | rough | drop | jump | broken | plaus |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| bank:20261207 | 6 legs | 1/.56 | 3/.60 | 5/.21 | 6/1 | 6/- | 0/.57 | 3/.64 | 5/.66 | 4/- | 2/1 | 5/1 | 0/1 | 3/.63 | 3/- | 3/1.00 | 49 | 0.74 |
| bank:20269126 | 8 legs | 2/.53 | 6/.22 | 0/- | 5/1 | 5/- | 0/.51 | 5/.39 | 5/.50 | 6/- | 0/1 | 4/1 | 0/1 | 5/.37 | 1/- | 6/.69 | 50 | 0.65 |
| bank:20277045 | 0 legs; lopsided | 0/- | 0/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 0/- | 1/- | 3 | 0.89 |
| bank:20284964 | 8 legs; tail, arms | 3/.51 | 3/.54 | 5/.19 | 7/1 | 7/- | 0/.52 | 6/.74 | 5/.69 | 6/- | 4/1 | 5/1 | 0/1 | 5/.73 | 4/- | 6/.68 | 66 | 0.72 |
| bank:20292883 | 4 legs; tail | 5/.33 | 4/.25 | 5/.42 | 7/1 | 8/- | 0/.38 | 1/.25 | 6/.35 | 5/- | 2/1 | 5/1 | 0/1 | 1/.24 | 2/- | 3/.99 | 54 | 0.60 |
| bank:20300802 | 4 legs; neck, tail, arms | 2/.27 | 4/.28 | 5/.50 | 10/1 | 6/- | 0/.48 | 1/.25 | 2/.17 | 3/- | 2/1 | 4/1 | 0/1 | 1/.25 | 2/.00 | 2/1.00 | 44 | 0.55 |
| bank:20308721 | 6 legs; tail, heavy_head, lopsided | 1/.47 | 7/.34 | 2/- | 4/1 | 3/- | 0/.43 | 5/.57 | 5/.62 | 6/- | 0/1 | 4/1 | 0/1 | 6/.56 | 0/- | 6/.76 | 49 | 0.70 |
| bank:20316640 | 6 legs; neck, lopsided | 4/.31 | 6/.61 | 5/.19 | 8/1 | 6/- | 0/.31 | 5/.77 | 6/.79 | 8/- | 4/1 | 6/1 | 1/1 | 6/.75 | 4/- | 8/.65 | 77 | 0.70 |
| bank:20324559 | 4 legs; neck | 2/.40 | 5/.80 | 4/.32 | 5/1 | 5/- | 1/.42 | 3/.42 | 5/.48 | 5/- | 1/1 | 6/1 | 1/1 | 5/.47 | 1/- | 5/.65 | 54 | 0.66 |
| bank:20332478 | 8 legs; tail | 2/.51 | 2/.42 | 4/.27 | 9/.91 | 5/- | 0/.45 | 5/.55 | 5/.37 | 4/- | 3/1 | 4/1 | 0/1 | 5/.56 | 4/.00 | 5/.93 | 57 | 0.61 |
| bank:20340397 | 4 legs; heavy_head | 2/.41 | 4/.26 | 3/.38 | 6/1 | 7/- | 0/.43 | 0/.25 | 2/.20 | 4/- | 1/1 | 5/1 | 0/1 | 3/.19 | 1/- | 2/.99 | 40 | 0.59 |
| bank:20348316 | 2 legs; tail, lopsided | 3/.33 | 4/.87 | 3/.54 | 3/1 | 3/- | 1/.42 | 1/.78 | 1/.82 | 3/- | 3/1 | 2/1 | 1/.73 | 1/.78 | 2/.00 | 1/.95 | 32 | 0.71 |
| bank:20356235 | 6 legs | 2/.57 | 3/.44 | 4/.28 | 10/1 | 4/- | 0/.52 | 4/.63 | 5/.46 | 5/- | 2/1 | 4/1 | 0/1 | 5/.47 | 3/.00 | 5/.86 | 56 | 0.63 |
| bank:20364154 | 8 legs; lopsided | 3/.29 | 2/.45 | 4/.23 | 8/.65 | 5/- | 0/.28 | 4/.51 | 6/.44 | 4/- | 0/1 | 4/1 | 1/1 | 4/.51 | 3/.00 | 5/.86 | 53 | 0.56 |
| bank:20372073 | 6 legs; tail | 3/.58 | 5/.59 | 5/.30 | 9/1 | 7/- | 0/.57 | 7/.62 | 6/.61 | 7/- | 4/1 | 4/1 | 0/1 | 7/.62 | 5/- | 7/.73 | 76 | 0.72 |
| bank:20379992 | 6 legs; tail | 2/.60 | 5/.59 | 0/- | 5/1 | 5/- | 0/.62 | 6/.76 | 5/.74 | 6/- | 0/1 | 5/1 | 0/1 | 6/.70 | 1/- | 6/.72 | 52 | 0.79 |
| bank:20387911 | 6 legs | 4/.57 | 4/.44 | 4/.27 | 10/1 | 7/- | 0/.62 | 3/.64 | 7/.74 | 6/- | 4/1 | 4/1 | 0/1 | 3/.64 | 5/.00 | 4/.99 | 65 | 0.69 |
| bank:20395830 | 6 legs; arms | 4/.57 | 4/.61 | 5/.19 | 8/1 | 6/- | 0/.58 | 7/.46 | 7/.68 | 7/- | 3/1 | 5/1 | 0/1 | 7/.46 | 4/- | 4/.85 | 71 | 0.70 |
| bank:20403749 | 4 legs; neck, tail | 3/.30 | 4/.33 | 5/.51 | 10/1 | 7/- | 0/.38 | 0/.25 | 4/.25 | 4/- | 2/1 | 5/1 | 0/1 | 3/.22 | 4/.41 | 3/.98 | 54 | 0.59 |
| bank:20411668 | 4 legs; neck | 1/.43 | 5/.81 | 1/- | 5/1 | 5/- | 1/.42 | 3/.50 | 5/.55 | 6/- | 2/1 | 5/1 | 1/1 | 4/.57 | 2/- | 4/.71 | 50 | 0.73 |
| bank:20419587 | 2 legs; arms | 6/.33 | 2/.88 | 5/- | 6/1 | 6/- | 5/.33 | 1/.86 | 3/.80 | 6/- | 4/1 | 6/.96 | 4/.39 | 1/.89 | 5/- | 3/.89 | 63 | 0.76 |
| bank:20427506 | 0 legs; tail, arms | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 1/- | 1/- | 5 | 0.89 |
| bank:20435425 | 4 legs; tail, heavy_head | 1/.50 | 5/.81 | 2/- | 6/1 | 4/- | 1/.52 | 5/.72 | 5/.60 | 6/- | 2/1 | 3/1 | 1/1 | 4/.66 | 1/- | 6/.62 | 52 | 0.77 |
| bank:20443344 | 4 legs; tail, lopsided | 4/.27 | 3/.25 | 5/.36 | 8/1 | 5/- | 0/.29 | 0/.26 | 3/.32 | 5/- | 2/1 | 5/1 | 0/1 | 0/.19 | 2/- | 3/1.00 | 45 | 0.58 |
| bank:20451263 | 4 legs; arms | 2/.51 | 5/.81 | 1/- | 3/1 | 5/- | 1/.53 | 0/.89 | 4/.85 | 5/- | 2/1 | 3/1 | 1/1 | 1/.81 | 3/- | 2/.88 | 38 | 0.84 |
| bank:20459182 | 4 legs; neck, tail | 2/.39 | 5/.79 | 5/.35 | 5/1 | 8/- | 2/.38 | 5/.55 | 5/.55 | 5/- | 2/1 | 4/1 | 4/1 | 5/.65 | 2/- | 5/.61 | 64 | 0.69 |
| bank:20467101 | 8 legs; heavy_head | 4/.47 | 4/.55 | 4/.23 | 5/1 | 4/- | 1/.46 | 5/.72 | 5/.62 | 7/- | 3/1 | 5/1 | 0/1 | 5/.67 | 4/- | 7/.77 | 63 | 0.71 |
| bank:20475020 | 6 legs | 1/.57 | 3/.60 | 5/.24 | 5/1 | 6/- | 0/.57 | 3/.62 | 6/.60 | 4/- | 1/1 | 5/1 | 0/1 | 6/.45 | 3/- | 4/.83 | 52 | 0.71 |
| bank:20482939 | 8 legs; neck | 3/.52 | 7/.37 | 4/- | 5/1 | 6/- | 0/.55 | 6/.66 | 6/.53 | 8/- | 4/1 | 5/1 | 0/1 | 6/.69 | 4/- | 7/.61 | 71 | 0.72 |
| bank:20490858 | 4 legs; tail, arms | 5/.29 | 5/.25 | 5/.35 | 7/1 | 5/- | 1/.38 | 3/.23 | 6/.34 | 7/- | 2/1 | 6/1 | 0/1 | 0/.21 | 2/- | 4/.99 | 58 | 0.59 |
| bank:20498777 | 6 legs; arms | 1/.56 | 4/.60 | 5/.18 | 7/1 | 6/- | 0/.60 | 3/.64 | 7/.52 | 5/- | 2/1 | 5/1 | 0/1 | 3/.64 | 4/- | 4/1.00 | 56 | 0.73 |
| bank:20506696 | 8 legs; tail | 3/.48 | 3/.41 | 4/.25 | 9/1 | 6/- | 0/.50 | 3/.41 | 7/.38 | 6/- | 3/1 | 4/1 | 0/1 | 4/.60 | 4/.00 | 4/.64 | 60 | 0.59 |
| bank:20514615 | 0 legs; neck, tail, heavy_head | 0/- | 0/- | 0/.00 | 2/- | 1/- | 0/- | 0/- | 0/- | 1/- | 1/- | 1/- | 0/.89 | 0/- | 1/- | 1/- | 8 | 0.44 |
| bank:20522534 | 8 legs | 4/.51 | 4/.55 | 6/.24 | 8/1 | 7/- | 1/.56 | 5/.73 | 6/.68 | 7/- | 4/1 | 5/1 | 1/1 | 6/.75 | 6/- | 6/.76 | 76 | 0.73 |
| bank:20530453 | 8 legs; tail | 3/.52 | 7/.46 | 5/- | 5/1 | 7/- | 0/.55 | 5/.64 | 6/.58 | 7/- | 2/1 | 5/1 | 1/1 | 5/.66 | 2/- | 6/.73 | 66 | 0.74 |
| bank:20538372 | 4 legs; neck, tail | 5/.25 | 5/.28 | 5/.50 | 10/1 | 7/- | 1/.38 | 1/.25 | 1/.23 | 5/- | 2/1 | 5/1 | 0/1 | 1/.25 | 2/.00 | 2/.99 | 52 | 0.55 |
| bank:20546291 | 4 legs; neck | 5/.35 | 4/.25 | 5/.40 | 7/1 | 8/- | 0/.38 | 0/.25 | 6/.24 | 2/- | 1/1 | 5/1 | 0/1 | 1/.24 | 1/- | 3/.72 | 48 | 0.57 |
| bank:20554210 | 8 legs; neck, heavy_head, arms | 4/.49 | 4/.42 | 4/.30 | 10/.88 | 6/- | 1/.48 | 7/.43 | 7/.61 | 7/- | 6/1 | 4/1 | 2/1 | 7/.42 | 6/.00 | 7/.63 | 82 | 0.59 |
| bank:20562129 | 0 legs; neck | 0/- | 0/- | 0/.00 | 2/- | 2/- | 0/- | 0/- | 0/- | 1/- | 1/- | 1/- | 0/.89 | 0/- | 1/- | 1/- | 9 | 0.44 |
| bank:20570048 | 6 legs; neck | 3/.56 | 4/.61 | 5/.18 | 8/1 | 7/- | 0/.57 | 6/.70 | 6/.79 | 6/- | 3/1 | 5/1 | 0/1 | 6/.67 | 3/- | 6/.94 | 68 | 0.75 |
| bank:20577967 | 8 legs; tail, arms | 0/.43 | 6/.22 | 0/- | 4/1 | 1/- | 0/.43 | 6/.31 | 6/.24 | 6/- | 0/1 | 4/1 | 0/1 | 6/.36 | 2/- | 6/.64 | 47 | 0.60 |
| bank:20585886 | 2 legs; neck, tail | 2/.37 | 3/.33 | 4/.71 | 6/.86 | 4/- | 0/.35 | 1/.85 | 1/.79 | 3/- | 1/1 | 4/.90 | 1/.62 | 1/.85 | 4/1 | 1/.84 | 36 | 0.73 |
| bank:20593805 | 4 legs; tail, arms | 2/.27 | 3/.25 | 5/.47 | 9/1 | 6/- | 1/.39 | 1/.25 | 1/.25 | 4/- | 1/1 | 3/1 | 1/1 | 1/.25 | 2/.00 | 2/1.00 | 42 | 0.55 |
| bank:20601724 | 8 legs; arms | 2/.51 | 2/.41 | 4/.28 | 10/1 | 5/- | 0/.49 | 2/.56 | 5/.37 | 3/- | 3/1 | 4/1 | 0/1 | 5/.57 | 4/.00 | 3/1.00 | 52 | 0.63 |
| bank:20609643 | 8 legs; tail | 3/.51 | 2/.49 | 4/.19 | 7/1 | 6/- | 0/.48 | 7/.37 | 7/.37 | 7/- | 4/1 | 5/1 | 0/1 | 7/.37 | 3/- | 7/.73 | 69 | 0.63 |
| bank:20617562 | 6 legs; arms | 1/.55 | 3/.61 | 5/.18 | 6/1 | 6/- | 0/.59 | 3/.63 | 7/.58 | 6/- | 1/1 | 5/1 | 0/1 | 5/.63 | 4/- | 5/1.00 | 57 | 0.73 |
| bank:20625481 | 8 legs | 4/.51 | 4/.53 | 5/.19 | 8/1 | 6/- | 0/.54 | 5/.65 | 5/.56 | 6/- | 3/1 | 5/1 | 0/1 | 6/.60 | 3/- | 6/.77 | 66 | 0.70 |
| bank:20633400 | 2 legs; neck, arms | 2/.43 | 1/.84 | 0/- | 5/1 | 2/- | 0/.41 | 1/.79 | 2/.78 | 4/- | 0/1 | 3/1 | 0/.52 | 1/.79 | 0/- | 2/.97 | 23 | 0.78 |
| bank:20641319 | 2 legs; neck, tail | 2/.77 | 3/.88 | 2/- | 7/.95 | 5/- | 1/.74 | 1/.84 | 3/.77 | 6/- | 6/1 | 7/.00 | 1/1 | 1/.82 | 4/- | 4/.88 | 53 | 0.79 |
| bank:20649238 | 8 legs; tail, heavy_head | 2/.48 | 3/.43 | 4/.21 | 7/1 | 5/- | 0/.49 | 6/.35 | 7/.36 | 7/- | 3/1 | 4/1 | 0/1 | 7/.36 | 4/- | 6/.68 | 65 | 0.61 |
| bank:20657157 | 8 legs | 3/.51 | 4/.53 | 5/.20 | 8/1 | 6/- | 0/.55 | 7/.71 | 7/.74 | 8/- | 4/1 | 5/1 | 1/1 | 7/.68 | 5/- | 7/.75 | 77 | 0.72 |
| bank:20665076 | 6 legs; tail, heavy_head, arms | 3/.52 | 3/.61 | 6/.06 | 8/1 | 6/- | 0/.57 | 6/.75 | 5/.71 | 6/- | 4/1 | 6/1 | 1/1 | 5/.77 | 4/- | 6/.65 | 69 | 0.72 |
| bank:20672995 | 4 legs; tail, lopsided, arms | 2/.31 | 7/.73 | 3/.41 | 7/1 | 7/- | 0/.30 | 3/.53 | 4/.58 | 6/- | 1/1 | 4/1 | 0/1 | 3/.53 | 0/- | 5/.80 | 52 | 0.68 |
| bank:20680914 | 8 legs; heavy_head | 2/.46 | 3/.53 | 0/- | 5/1 | 6/- | 0/.48 | 5/.55 | 5/.58 | 7/- | 3/1 | 5/1 | 0/1 | 5/.58 | 4/- | 7/.64 | 57 | 0.71 |
| bank:20688833 | 8 legs; neck, tail, wings | 1/.51 | 2/.42 | 4/.29 | 10/1 | 6/- | 0/.50 | 5/.51 | 6/.35 | 6/- | 3/1 | 4/1 | 0/1 | 4/.46 | 4/.00 | 6/.71 | 61 | 0.60 |
| bank:20696752 | 8 legs | 3/.52 | 4/.54 | 0/- | 5/1 | 7/- | 0/.53 | 6/.70 | 7/.66 | 7/- | 3/1 | 5/1 | 0/1 | 6/.68 | 2/- | 7/.75 | 62 | 0.76 |
| bank:20704671 | 8 legs; tail, lopsided | 3/.04 | 6/.20 | 1/- | 7/1 | 4/- | 1/.03 | 5/.31 | 6/.43 | 6/- | 2/1 | 6/1 | 1/1 | 2/.42 | 1/- | 4/.82 | 55 | 0.57 |
| bank:20712590 | 4 legs | 2/.30 | 6/.71 | 5/.36 | 7/1 | 5/- | 1/.32 | 3/.39 | 4/.44 | 5/- | 1/1 | 5/1 | 3/1 | 4/.44 | 1/- | 3/.66 | 55 | 0.63 |
| bank:20720509 | 8 legs | 3/.52 | 4/.28 | 0/- | 5/1 | 6/- | 0/.53 | 5/.65 | 6/.83 | 6/- | 2/1 | 5/1 | 0/1 | 5/.65 | 4/- | 6/.60 | 57 | 0.73 |
| bank:20728428 | 6 legs; neck, lopsided, arms | 3/.32 | 1/.60 | 4/.15 | 8/1 | 6/- | 0/.31 | 5/.62 | 8/.47 | 7/- | 0/1 | 5/1 | 0/1 | 5/.62 | 0/- | 4/1.00 | 56 | 0.68 |
| canon:aceitera | 2 legs | 0/.45 | 2/.97 | 0/- | 2/1 | 0/- | 0/.45 | 1/.89 | 2/.88 | 2/- | 0/1.00 | 1/1 | 1/.63 | 1/.89 | 1/- | 2/.91 | 15 | 0.83 |
| canon:aguijon | 0 legs | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 0/- | 1/- | 3 | 0.89 |
| canon:arponera | 0 legs | 0/- | 1/- | 0/- | 0/- | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 0/- | 0/.89 | 0/- | 0/- | 1/- | 3 | 0.89 |
| canon:atalaya | 4 legs | 2/.43 | 2/.33 | 3/.45 | 5/1 | 5/- | 1/.41 | 1/.92 | 2/.90 | 4/- | 1/1 | 3/1 | 2/1 | 1/.89 | 3/.00 | 3/.94 | 38 | 0.71 |
| canon:cierzo | 4 legs | 1/.51 | 1/.22 | 0/- | 3/1 | 4/- | 1/.57 | 0/.25 | 1/.25 | 2/- | 0/1 | 2/1 | 1/1 | 0/.25 | 3/.00 | 2/1.00 | 21 | 0.59 |
| canon:globo | 0 legs | 0/- | 0/- | 0/.00 | 3/- | 0/- | 0/- | 0/- | 1/- | 2/- | 1/- | 2/- | 0/.89 | 0/- | 1/- | 3/- | 13 | 0.44 |
| canon:hondero | 2 legs | 4/.44 | 2/.33 | 3/- | 4/1 | 7/- | 3/.43 | 1/.33 | 2/.33 | 2/- | 2/1 | 4/1 | 3/.69 | 1/.33 | 4/- | 2/.74 | 44 | 0.60 |
| canon:lanudo | 4 legs | 0/.02 | 1/.12 | 0/- | 5/1 | 1/- | 0/.00 | 0/.23 | 2/.24 | 4/- | 0/1 | 4/1 | 0/1 | 0/.22 | 2/- | 2/.62 | 21 | 0.50 |
| canon:odrero | 4 legs | 0/.00 | 1/.15 | 0/- | 5/1 | 1/- | 0/.00 | 0/.25 | 1/.29 | 3/- | 0/1 | 5/1 | 0/1 | 1/.24 | 0/- | 2/.62 | 19 | 0.50 |
| canon:saltarroca | 4 legs | 1/.00 | 1/.66 | 0/- | 5/1 | 0/- | 0/.00 | 1/.63 | 1/.66 | 4/- | 0/1 | 4/1 | 0/1 | 1/.66 | 3/- | 2/.87 | 23 | 0.68 |
| canon:tejedora | 8 legs | 3/.51 | 3/.33 | 3/- | 5/1 | 4/- | 3/.51 | 3/.38 | 4/.17 | 4/- | 3/1 | 5/1 | 3/1 | 3/.31 | 5/- | 4/.67 | 55 | 0.63 |
| canon:tizon | 0 legs | 0/- | 0/- | 1/.00 | 2/- | 0/- | 0/- | 0/- | 0/- | 1/- | 0/- | 1/- | 0/.89 | 0/- | 1/- | 1/- | 7 | 0.44 |
| canon:tragarenas | 0 legs | 0/- | 0/- | 0/.00 | 2/- | 2/- | 0/- | 0/- | 0/- | 1/- | 1/- | 1/- | 0/.89 | 0/- | 1/- | 2/- | 10 | 0.44 |
| canon:trampero | 4 legs | 1/.00 | 0/.72 | 1/- | 7/1 | 3/- | 1/.00 | 0/.74 | 0/.71 | 5/- | 1/1 | 7/1 | 1/1 | 0/.74 | 6/- | 4/.86 | 37 | 0.71 |
| canon:vinagron | 4 legs | 1/.73 | 0/.64 | 0/- | 6/1 | 0/- | 0/.71 | 0/.69 | 0/.66 | 7/- | 0/1 | 4/1 | 0/1 | 0/.67 | 4/- | 4/.88 | 26 | 0.82 |
| zoo:centipede | 8 legs | 1/.52 | 1/.54 | 0/- | 5/1 | 8/- | 0/.52 | 6/.29 | 6/.27 | 6/- | 1/1 | 4/1 | 0/1 | 6/.35 | 3/- | 6/.64 | 53 | 0.65 |
| zoo:giant | 4 legs | 1/.38 | 1/.33 | 2/.50 | 10/1 | 5/- | 0/.43 | 1/.25 | 0/.21 | 1/- | 2/1 | 2/1 | 0/1 | 1/.25 | 2/.00 | 1/.88 | 29 | 0.56 |
| zoo:hero | 4 legs | 1/.39 | 1/.22 | 3/.38 | 4/1 | 4/- | 0/.43 | 1/.25 | 0/.25 | 2/- | 1/1 | 2/1 | 0/1 | 1/.25 | 2/.00 | 1/1.00 | 23 | 0.55 |
| zoo:hexapod | 6 legs | 1/.58 | 2/.61 | 0/- | 4/1 | 5/- | 0/.58 | 2/.62 | 6/.56 | 5/- | 2/1 | 3/1 | 0/1 | 5/.58 | 2/- | 3/.99 | 40 | 0.77 |
| zoo:longneck | 4 legs | 0/.40 | 0/.25 | 3/.31 | 3/1 | 8/- | 0/.38 | 1/.25 | 0/.25 | 2/- | 0/1 | 2/1 | 0/1 | 0/.25 | 4/.00 | 1/1.00 | 24 | 0.54 |
| zoo:mite | 2 legs | 0/.33 | 1/.86 | 0/- | 2/1 | 0/- | 0/.33 | 0/.88 | 1/.89 | 3/- | 0/1 | 1/1 | 0/.65 | 0/.89 | 1/- | 1/.92 | 10 | 0.80 |
| zoo:trotter | 4 legs | 0/.46 | 2/.84 | 2/.30 | 2/1 | 2/- | 0/.49 | 2/.63 | 3/.60 | 4/- | 0/1 | 2/1 | 0/1 | 2/.67 | 1/- | 2/.65 | 24 | 0.72 |

## Not covered (and why)

- **swimming**: the C stage world has no swim state (water deeper than 0.7 m blocks a body, a jump over water above 0.3 m is refused) and the rig has no water behaviour.
- **shallow-water wading**: no wading state in C or in the rig: a shallow course would measure plain walking.
- **shove**: no impulse operation in the C world (debug ops: teleport, spawn, kill, heal, clock, flags, param, grant); a teleport would test the teleport.
- **death ragdoll**: A213 is not built; the course name `death` is reserved and reports not covered.
- **flight**: the stage world has no flying body; wings are generated as decoration on walkers only.
- **one-sided legs**: the rig builds legs in mirrored pairs and ignores `single` on a leg, so the generator cannot make them.
