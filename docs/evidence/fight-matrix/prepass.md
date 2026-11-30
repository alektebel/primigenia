# Fight matrix pre-pass (LL-2)

Made by `make fight-matrix` (apps/fight_matrix.c) on the C stage world: 40 seeds per bot, 4 bots (masher, decent, skilled, escape), 20 s on the CPU. Same orders as the arenas (standing ATTACK, face-off headings, dodges), no Godot. Scenarios: `data/fight-matrix/scenarios.json`. Machine-readable: `prepass.json`.

## Summary

- Fight scenarios: **45** (45 run on the C core, **0 need C**, 40 carry a STAND-IN; up to 4 wild foes at once since CR-1).
- Dropped by the filters (never reach the owner): **0** of 45.
- Tier mismatches among the 45 kept: **33**. A mismatch is reported, not tuned.
- **"Attack pushes the foe away instead of hitting"** (an attack order of the masher, decent or skilled bot that ends with the gap grown by 1 m or more and no damage dealt): **0 of 45** runnable fight scenarios show it in at least 10% of the runs; 51 of 62782 attack orders (0.1%) end that way, in 51 of 5400 runs (0.9%). Cause by displacement: the foe moved away 32, the player moved away 7, overshoot or other 12. A further 640 orders also ended with the gap grown and no damage, but the foe was fleeing on its own order (chase-downs): not counted. Explained, not counted: 1060 ended with the player feared by a roar (the control move working) 264 with the foe dodging or lunging out of reach (a miss) and 119 with the foe strafing or stepping back (face-off spacing, hurt retreat).
- **Chasing a fleeing foe** (play-1128 note 00ee08; masher, decent, skilled): 5409 attack orders were given while the foe fled; 492 of them (9.1%) landed damage; the player landed **1283 hits on fleeing foes** in 207385 fleeing ticks (16.2 s per hit).
- Social scenarios: **20**; pass condition met in all seeds: 14; dropped: 2; result differs from the intended one: **4**.

## Fight scenarios

| id | title | intended | measured | decent | skilled | masher | gap | escape | median s | push % runs | status | tier check |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| fm_001 | Prologue: raider scout with your 2 siblings | easy | easy | 100% | 100% | 100% | 0 | 100% | 4.5 | 2% | ok | decent win 100% (easy 85-95) |
| fm_002 | Prologue: Garfio alone | hard | must_flee | 0% | 40% | 0% | 40 | 100% | 6.9 | 0% | ok | skilled win 40% (hard needs 75+) |
| si_003 | **STAND-IN** Prologue: Garfio with one friend | fair | easy | 95% | 95% | 60% | 35 | 100% | 6.5 | 1% | ok | decent win 95% (fair 55-75) |
| si_004 | **STAND-IN** Prologue: the giant at the pass, straight fight | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 15.3 | 0% | ok | ok |
| fm_005 | Big v small chase-down | easy | easy | 100% | 100% | 100% | 0 | 100% | 4.7 | 0% | ok | decent win 100% (easy 85-95) |
| si_006 | **STAND-IN** Pack v giant, straight (stands in for the pit) | hard | none | 38% | 28% | 38% | -10 | 100% | 18.0 | 2% | ok | skilled win 28% (hard needs 75+); masher win 38% (hard needs 35 or less); skill gap -10 points (hard needs 40+) |
| si_007 | **STAND-IN** 1 v pack, ambush, small v big, ojal, roar | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 4.6 | 0% | ok | ok |
| si_008 | **STAND-IN** 1 v pack, face-off, big v small, defender, spit | hard | none | 18% | 32% | 8% | 25 | 100% | 5.9 | 2% | ok | skilled win 32% (hard needs 75+); skill gap 25 points (hard needs 40+) |
| si_009 | **STAND-IN** pack v 1, chase-down, big v small, support, volley | easy | easy | 90% | 98% | 100% | -2 | 100% | 53.3 | 0% | ok | median fight 53 s (easy up to 25 s) |
| si_010 | **STAND-IN** pack v pack, escape, small v big, thrower, volley | must_flee | must_flee | 8% | 12% | 0% | 12 | 100% | 7.6 | 2% | ok | ok |
| si_011 | **STAND-IN** 1 v pack, chase-down, equal, spitter, horn | fair | easy | 92% | 32% | 98% | -65 | 100% | 14.1 | 0% | ok | decent win 92% (fair 55-75) |
| fm_012 | pack v pack, ambush, big v small, melee, horn | fair | easy | 98% | 92% | 98% | -5 | 100% | 4.7 | 2% | ok | decent win 98% (fair 55-75) |
| si_013 | **STAND-IN** pack v 1, escape, equal, defender, roar | hard | hard | 78% | 88% | 0% | 88 | 100% | 5.8 | 1% | ok | ok |
| si_014 | **STAND-IN** pack v pack, face-off, small v big, support, flame | fair | fair | 60% | 38% | 68% | -30 | 100% | 25.7 | 4% | ok | ok |
| si_015 | **STAND-IN** 1v1, chase-down, small v big, spitter, spit | easy | easy | 100% | 98% | 100% | -2 | 100% | 67.8 | 0% | ok | decent win 100% (easy 85-95); median fight 68 s (easy up to 25 s) |
| si_016 | **STAND-IN** pack v pack, ambush, equal, ojal, spit | hard | fair | 55% | 58% | 75% | -18 | 100% | 4.9 | 3% | ok | skilled win 58% (hard needs 75+); masher win 75% (hard needs 35 or less); skill gap -18 points (hard needs 40+) |
| si_017 | **STAND-IN** 1v1, face-off, big v small, thrower, roar | fair | easy | 100% | 92% | 100% | -8 | 100% | 4.9 | 0% | ok | decent win 100% (fair 55-75) |
| fm_018 | 1 v pack, escape, small v big, melee, flame | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 3.9 | 0% | ok | ok |
| si_019 | **STAND-IN** pack v pack, chase-down, big v small, spitter, starter | easy | easy | 100% | 100% | 100% | 0 | 100% | 8.4 | 1% | ok | decent win 100% (easy 85-95) |
| si_020 | **STAND-IN** 1v1, escape, small v big, defender, horn | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 4.2 | 0% | ok | ok |
| si_021 | **STAND-IN** 1v1, ambush, big v small, ojal, flame | fair | fair | 58% | 55% | 100% | -45 | 100% | 4.4 | 0% | ok | ok |
| si_022 | **STAND-IN** pack v 1, ambush, small v big, ojal, starter | fair | must_flee | 5% | 5% | 42% | -38 | 100% | 5.2 | 3% | ok | decent win 5% (fair 55-75) |
| si_023 | **STAND-IN** pack v giant, ambush, giant, giant, volley | fair | none | 35% | 25% | 18% | 8 | 100% | 19.7 | 2% | ok | decent win 35% (fair 55-75) |
| si_024 | **STAND-IN** 1 v pack, escape, equal, thrower, starter | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 4.2 | 0% | ok | ok |
| si_025 | **STAND-IN** pack v 1, chase-down, equal, spitter, flame | easy | easy | 100% | 100% | 100% | 0 | 100% | 57.6 | 0% | ok | decent win 100% (easy 85-95); median fight 58 s (easy up to 25 s) |
| si_026 | **STAND-IN** 1 v pack, face-off, equal, support, volley | fair | must_flee | 2% | 2% | 98% | -95 | 100% | 17.2 | 0% | ok | decent win 2% (fair 55-75) |
| si_027 | **STAND-IN** pack v 1, face-off, small v big, thrower, horn | fair | none | 78% | 95% | 40% | 55 | 100% | 8.8 | 0% | ok | decent win 78% (fair 55-75) |
| si_028 | **STAND-IN** 1v1, escape, giant, giant, spit | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 7.7 | 0% | ok | ok |
| si_029 | **STAND-IN** pack v pack, chase-down, big v small, support, roar | easy | easy | 85% | 85% | 100% | -15 | 100% | 14.8 | 1% | ok | ok |
| si_030 | **STAND-IN** 1v1, face-off, equal, spitter, volley | easy | easy | 100% | 100% | 100% | 0 | 100% | 9.9 | 0% | ok | decent win 100% (easy 85-95) |
| si_031 | **STAND-IN** pack v giant, face-off, giant, giant, roar | fair | none | 38% | 28% | 40% | -12 | 100% | 18.0 | 2% | ok | decent win 38% (fair 55-75) |
| si_032 | **STAND-IN** pack v pack, escape, equal, defender, starter | must_flee | none | 32% | 38% | 10% | 28 | 100% | 6.7 | 5% | ok | decent win 32% (must flee: 10 or less) |
| si_033 | **STAND-IN** 1v1, chase-down, equal, support, starter | easy | fair | 72% | 35% | 100% | -65 | 100% | 51.5 | 0% | ok | decent win 72% (easy 85-95); median fight 52 s (easy up to 25 s) |
| si_034 | **STAND-IN** pack v 1, face-off, equal, thrower, spit | easy | easy | 100% | 100% | 75% | 25 | 100% | 6.1 | 0% | ok | decent win 100% (easy 85-95) |
| si_035 | **STAND-IN** pack v giant, face-off, giant, giant, flame | fair | none | 38% | 28% | 40% | -12 | 100% | 18.0 | 2% | ok | decent win 38% (fair 55-75) |
| si_036 | **STAND-IN** pack v giant, ambush, giant, giant, horn | fair | none | 35% | 28% | 15% | 12 | 100% | 19.7 | 3% | ok | decent win 35% (fair 55-75) |
| si_037 | **STAND-IN** 1v1, face-off, small v big, defender, volley | hard | must_flee | 0% | 0% | 0% | 0 | 100% | 8.6 | 0% | ok | skilled win 0% (hard needs 75+); skill gap 0 points (hard needs 40+) |
| si_038 | **STAND-IN** pack v pack, face-off, big v small, support, spit | easy | easy | 92% | 70% | 100% | -30 | 100% | 16.1 | 2% | ok | ok |
| si_039 | **STAND-IN** pack v 1, face-off, big v small, thrower, flame | easy | easy | 100% | 100% | 100% | 0 | 100% | 4.6 | 1% | ok | decent win 100% (easy 85-95) |
| si_040 | **STAND-IN** 1 v pack, chase-down, small v big, support, horn | fair | must_flee | 0% | 0% | 0% | 0 | 100% | 16.9 | 0% | ok | decent win 0% (fair 55-75) |
| si_041 | **STAND-IN** 1v1, face-off, big v small, defender, flame | fair | easy | 100% | 100% | 100% | 0 | 100% | 5.9 | 0% | ok | decent win 100% (fair 55-75) |
| si_042 | **STAND-IN** 1 v pack, ambush, equal, ojal, horn | must_flee | none | 20% | 8% | 100% | -92 | 100% | 4.7 | 0% | ok | decent win 20% (must flee: 10 or less) |
| si_043 | **STAND-IN** pack v 1, face-off, small v big, spitter, roar | easy | easy | 100% | 100% | 100% | 0 | 100% | 65.3 | 0% | ok | decent win 100% (easy 85-95); median fight 65 s (easy up to 25 s) |
| si_044 | **STAND-IN** 1v1, ambush, small v big, ojal, volley | hard | must_flee | 0% | 0% | 2% | -2 | 100% | 4.5 | 0% | ok | skilled win 0% (hard needs 75+); skill gap -2 points (hard needs 40+) |
| si_045 | **STAND-IN** pack v giant, ambush, giant, giant, spit | fair | none | 35% | 25% | 18% | 8 | 100% | 19.7 | 2% | ok | decent win 35% (fair 55-75) |

## Distances, hits and tells (decent bot)

| id | mean gap m | min gap m | hits given | hits taken | wind-ups | wind-up ticks | faced % | visible % |
|---|---|---|---|---|---|---|---|---|
| fm_001 | 4.80 | -0.06 | 1.07 | 0.57 | 80 | 3.2 | 79 | 79 |
| fm_002 | 2.10 | 0.01 | 4.45 | 5.70 | 237 | 3.0 | 85 | 85 |
| si_003 | 3.14 | -0.05 | 3.38 | 2.98 | 181 | 3.0 | 81 | 81 |
| si_004 | 0.86 | -0.00 | 7.92 | 6.08 | 316 | 3.7 | 92 | 92 |
| fm_005 | 1.72 | 0.44 | 2.00 | 2.00 | 80 | 3.0 | 50 | 50 |
| si_006 | 1.17 | -0.29 | 11.05 | 5.20 | 407 | 3.6 | 97 | 97 |
| si_007 | 1.34 | -0.08 | 1.57 | 5.30 | 114 | 3.0 | 68 | 68 |
| si_008 | 2.94 | -0.02 | 2.95 | 4.95 | 149 | 3.7 | 87 | 87 |
| si_009 | 8.80 | -0.06 | 0.57 | 0.62 | 26 | 6.0 | 0 | 0 |
| si_010 | 3.75 | -0.41 | 3.33 | 2.20 | 198 | 3.8 | 95 | 95 |
| si_011 | 1.90 | -0.06 | 4.92 | 1.77 | 280 | 6.0 | 89 | 89 |
| fm_012 | 2.41 | -0.03 | 1.35 | 2.25 | 105 | 3.0 | 54 | 54 |
| si_013 | 3.57 | -0.11 | 2.75 | 0.97 | 148 | 3.2 | 90 | 90 |
| si_014 | 3.30 | -0.14 | 4.45 | 4.28 | 293 | 6.0 | 63 | 63 |
| si_015 | 10.88 | -0.00 | 7.85 | 0.93 | 156 | 6.0 | 100 | 100 |
| si_016 | 2.33 | -0.19 | 1.30 | 3.45 | 109 | 3.0 | 52 | 52 |
| si_017 | 4.02 | -0.00 | 2.25 | 2.12 | 112 | 3.7 | 96 | 96 |
| fm_018 | 1.51 | -0.05 | 1.25 | 2.70 | 90 | 3.0 | 61 | 61 |
| si_019 | 4.76 | -0.00 | 1.30 | 0.25 | 81 | 6.0 | 81 | 81 |
| si_020 | 1.73 | -0.00 | 2.08 | 2.62 | 125 | 3.4 | 90 | 90 |
| si_021 | 1.43 | -0.00 | 1.50 | 3.75 | 120 | 3.0 | 54 | 54 |
| si_022 | 2.32 | -0.23 | 1.90 | 4.92 | 128 | 3.0 | 68 | 68 |
| si_023 | 0.90 | -0.23 | 11.15 | 5.17 | 438 | 3.7 | 96 | 96 |
| si_024 | 2.10 | -0.10 | 1.98 | 2.90 | 107 | 3.4 | 95 | 95 |
| si_025 | 9.83 | -0.07 | 1.85 | 0.10 | 31 | 6.0 | 94 | 94 |
| si_026 | 3.41 | -0.02 | 1.00 | 5.45 | 175 | 6.0 | 23 | 23 |
| si_027 | 3.39 | -0.25 | 5.88 | 3.02 | 272 | 3.6 | 98 | 98 |
| si_028 | 0.93 | -0.00 | 2.95 | 2.62 | 144 | 4.5 | 74 | 74 |
| si_029 | 4.16 | -0.01 | 0.85 | 2.23 | 141 | 6.0 | 26 | 26 |
| si_030 | 8.58 | -0.00 | 3.08 | 0.38 | 92 | 6.0 | 100 | 100 |
| si_031 | 1.18 | -0.29 | 11.07 | 5.20 | 406 | 3.6 | 97 | 97 |
| si_032 | 3.73 | -0.20 | 2.90 | 2.08 | 178 | 3.5 | 85 | 85 |
| si_033 | 7.05 | -0.00 | 2.40 | 4.12 | 196 | 6.0 | 10 | 10 |
| si_034 | 4.33 | -0.09 | 2.60 | 1.88 | 151 | 3.4 | 89 | 89 |
| si_035 | 1.18 | -0.29 | 11.07 | 5.20 | 406 | 3.6 | 97 | 97 |
| si_036 | 0.91 | -0.23 | 11.05 | 5.17 | 434 | 3.7 | 96 | 96 |
| si_037 | 1.71 | -0.00 | 5.45 | 5.92 | 281 | 3.4 | 92 | 92 |
| si_038 | 3.98 | -0.00 | 1.05 | 2.55 | 151 | 6.0 | 23 | 23 |
| si_039 | 6.06 | -0.05 | 1.15 | 1.10 | 75 | 3.8 | 93 | 93 |
| si_040 | 2.81 | -0.07 | 1.25 | 5.88 | 178 | 6.0 | 34 | 34 |
| si_041 | 2.74 | -0.00 | 3.42 | 3.17 | 155 | 3.2 | 95 | 95 |
| si_042 | 1.36 | -0.17 | 1.70 | 5.08 | 131 | 3.0 | 60 | 60 |
| si_043 | 11.58 | -0.07 | 4.45 | 0.10 | 76 | 6.0 | 100 | 100 |
| si_044 | 1.34 | -0.21 | 1.82 | 5.33 | 121 | 3.0 | 69 | 69 |
| si_045 | 0.90 | -0.23 | 11.15 | 5.17 | 438 | 3.7 | 96 | 96 |

## Push instead of hit, per scenario (masher, decent, skilled)

| id | attack orders | ended with no damage and the gap grown 1 m+ | foe moved away | player moved away | overshoot | runs with it | foe was fleeing (not counted) |
|---|---|---|---|---|---|---|---|
| fm_001 | 583 | 2 | 1 | 0 | 1 | 2 of 120 | 0 |
| fm_002 | 1159 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_003 | 1070 | 1 | 1 | 0 | 0 | 1 of 120 | 0 |
| si_004 | 1993 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| fm_005 | 718 | 0 | 0 | 0 | 0 | 0 of 120 | 32 |
| si_006 | 2429 | 2 | 2 | 0 | 0 | 2 of 120 | 0 |
| si_007 | 789 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_008 | 1082 | 2 | 0 | 2 | 0 | 2 of 120 | 0 |
| si_009 | 1324 | 0 | 0 | 0 | 0 | 0 of 120 | 46 |
| si_010 | 1080 | 2 | 1 | 0 | 1 | 2 of 120 | 0 |
| si_011 | 1593 | 0 | 0 | 0 | 0 | 0 of 120 | 7 |
| fm_012 | 809 | 3 | 0 | 1 | 2 | 3 of 120 | 0 |
| si_013 | 815 | 1 | 1 | 0 | 0 | 1 of 120 | 0 |
| si_014 | 2517 | 5 | 4 | 0 | 1 | 5 of 120 | 0 |
| si_015 | 2706 | 0 | 0 | 0 | 0 | 0 of 120 | 165 |
| si_016 | 838 | 4 | 3 | 1 | 0 | 4 of 120 | 0 |
| si_017 | 868 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| fm_018 | 687 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_019 | 1073 | 1 | 0 | 0 | 1 | 1 of 120 | 1 |
| si_020 | 821 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_021 | 584 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_022 | 896 | 4 | 2 | 1 | 1 | 4 of 120 | 0 |
| si_023 | 2312 | 3 | 3 | 0 | 0 | 3 of 120 | 0 |
| si_024 | 734 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_025 | 1140 | 0 | 0 | 0 | 0 | 0 of 120 | 46 |
| si_026 | 1846 | 0 | 0 | 0 | 0 | 0 of 120 | 5 |
| si_027 | 1615 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_028 | 1182 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_029 | 1530 | 1 | 0 | 1 | 0 | 1 of 120 | 1 |
| si_030 | 1545 | 0 | 0 | 0 | 0 | 0 of 120 | 57 |
| si_031 | 2420 | 2 | 2 | 0 | 0 | 2 of 120 | 0 |
| si_032 | 1043 | 6 | 2 | 0 | 4 | 6 of 120 | 0 |
| si_033 | 2455 | 0 | 0 | 0 | 0 | 0 of 120 | 42 |
| si_034 | 918 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_035 | 2420 | 2 | 2 | 0 | 0 | 2 of 120 | 0 |
| si_036 | 2320 | 4 | 4 | 0 | 0 | 4 of 120 | 0 |
| si_037 | 1487 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_038 | 1712 | 2 | 0 | 1 | 1 | 2 of 120 | 6 |
| si_039 | 608 | 1 | 1 | 0 | 0 | 1 of 120 | 0 |
| si_040 | 2091 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_041 | 911 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_042 | 687 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_043 | 2249 | 0 | 0 | 0 | 0 | 0 of 120 | 232 |
| si_044 | 811 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_045 | 2312 | 3 | 3 | 0 | 0 | 3 of 120 | 0 |

## Chasing a fleeing foe, per scenario (masher, decent, skilled; only scenarios where a foe fled)

| id | orders while the foe fled | of them with damage | hits on the fleeing foe | fleeing ticks | median fight s (decent) |
|---|---|---|---|---|---|
| fm_005 | 237 | 0 | 120 | 4355 | 4.7 |
| si_009 | 899 | 0 | 62 | 30773 | 53.3 |
| si_011 | 40 | 24 | 15 | 183 | 14.1 |
| si_015 | 1237 | 169 | 344 | 47070 | 67.8 |
| si_019 | 38 | 3 | 21 | 191 | 8.4 |
| si_025 | 568 | 38 | 117 | 29564 | 57.6 |
| si_026 | 35 | 19 | 19 | 174 | 17.2 |
| si_029 | 38 | 3 | 21 | 197 | 14.8 |
| si_030 | 626 | 40 | 120 | 29979 | 9.9 |
| si_033 | 398 | 51 | 120 | 19643 | 51.5 |
| si_038 | 40 | 1 | 13 | 198 | 16.1 |
| si_043 | 1253 | 144 | 311 | 45058 | 65.3 |

## Several wild fighters at once (CR-1; decent bot unless marked)

One fight, up to 4 foes (the group of the scenario), the player and its siblings. Pile-on: ticks with more than 2 wind-ups aimed at the player at once (plan 5.2: at most 1 % of ticks). Spacing breaks: wind-up starts on the player closer than 0.4 s (must be 0). Joins and leaves are per run.

| id | foes | most foes at once | pile-on over 2 % of ticks | spacing breaks | joins | leaves | decent win | skilled win | masher win |
|---|---|---|---|---|---|---|---|---|---|
| si_007 | 4 | 4 | 0.00 | 0 | 2.85 | 0.00 | 0% | 0% | 0% |
| si_008 | 3 | 3 | 0.00 | 0 | 1.85 | 0.85 | 18% | 32% | 8% |
| si_010 | 2 | 2 | 0.00 | 0 | 1.00 | 0.33 | 8% | 12% | 0% |
| si_011 | 3 | 3 | 0.00 | 0 | 1.68 | 1.60 | 92% | 32% | 98% |
| fm_012 | 2 | 2 | 0.00 | 0 | 0.80 | 0.80 | 98% | 92% | 98% |
| si_014 | 2 | 2 | 0.00 | 2 | 1.00 | 1.00 | 60% | 38% | 68% |
| si_016 | 4 | 4 | 0.00 | 0 | 2.20 | 1.52 | 55% | 58% | 75% |
| fm_018 | 3 | 3 | 0.00 | 0 | 1.68 | 0.00 | 0% | 0% | 0% |
| si_019 | 2 | 2 | 0.00 | 0 | 0.97 | 0.97 | 100% | 100% | 100% |
| si_021 | 4 | 4 | 0.00 | 0 | 1.38 | 0.93 | 58% | 55% | 100% |
| si_022 | 4 | 4 | 0.00 | 1 | 2.95 | 0.70 | 5% | 5% | 42% |
| si_024 | 3 | 3 | 0.00 | 0 | 1.70 | 0.00 | 0% | 0% | 0% |
| si_026 | 3 | 3 | 0.00 | 0 | 2.00 | 0.45 | 2% | 2% | 98% |
| si_029 | 2 | 2 | 0.00 | 0 | 1.00 | 1.00 | 85% | 85% | 100% |
| si_032 | 2 | 2 | 0.00 | 0 | 1.00 | 0.75 | 32% | 38% | 10% |
| si_038 | 2 | 2 | 0.00 | 0 | 1.00 | 1.00 | 92% | 70% | 100% |
| si_040 | 3 | 3 | 0.00 | 0 | 2.00 | 0.07 | 0% | 0% | 0% |
| si_042 | 4 | 4 | 0.00 | 0 | 2.27 | 0.55 | 20% | 8% | 100% |
| si_044 | 4 | 4 | 0.00 | 0 | 2.90 | 0.00 | 0% | 0% | 2% |

## Social scenarios (song arena)

Pass condition: the chain ends as intended (bonded, joined, or refused with the right reason). Sequence: approach (walk, run, bite), befriend (echo song or gift), then U (kin, bonded non-kin, send home and recruit again). Only Rondo sings (stage_song.c); a gift has no key in the Godot arena yet, so gift scenarios are watch-only there.

| id | scenario | intended | got | pass % | act intended | act got | mean s | status |
|---|---|---|---|---|---|---|---|---|
| sm_001 | Rondo: walk, echo, slots free, recruit bonded nonkin | joined | joined | 90% | bonded | bonded | 32.9 | ok |
| sm_002 | Rondo: walk, echo, slots full, recruit send home | joined | joined | 90% | bonded | bonded | 33.9 | ok |
| sm_003 | Rondo: walk, echo, slots full, recruit kin | refused: slots_full | refused: slots_full | 100% | bonded | bonded | 42.3 | ok |
| sm_004 | Zanco: walk, gift, slots free, recruit bonded nonkin | joined | refused: scared | 0% | bonded | refused: scared | 16.1 | no_contact |
| sm_005 | Babosa: walk, gift, slots free, recruit send home | joined | joined | 100% | bonded | bonded | 16.8 | ok |
| sm_006 | Espinodo: run, gift, slots full, recruit kin | refused: hostile | refused: hostile | 100% | refused: hostile | refused: hostile | 2.3 | under_3s |
| sm_007 | Corona: bite, echo, slots full, recruit bonded nonkin | refused: fight | refused: fight | 100% | refused: fight | refused: fight | 10.0 | ok |
| sm_008 | Garfio: bite, gift, slots free, recruit send home | refused: fight | refused: fight | 100% | refused: fight | refused: fight | 12.4 | ok |
| sm_009 | Babosa: run, echo, slots full, recruit bonded nonkin | refused: no_voice | refused: no_voice | 100% | refused: no_voice | refused: no_voice | 33.0 | ok |
| sm_010 | Corona: run, gift, slots free, recruit send home | refused: scared | joined | 0% | refused: scared | bonded | 8.2 | differs |
| sm_011 | Zanco: bite, echo, slots full, recruit kin | refused: fight | refused: fight | 100% | refused: fight | refused: fight | 10.0 | ok |
| sm_012 | Garfio: run, echo, slots full, recruit kin | refused: hostile | refused: slots_full | 0% | refused: hostile | refused: no_voice | 42.7 | differs |
| sm_013 | Espinodo: bite, echo, slots free, recruit send home | refused: fight | refused: fight | 100% | refused: fight | refused: fight | 9.7 | ok |
| sm_014 | Espinodo: walk, gift, slots free, recruit bonded nonkin | refused: hostile | refused: hostile | 100% | refused: hostile | refused: hostile | 9.6 | ok |
| sm_015 | Garfio: walk, echo, slots free, recruit bonded nonkin | refused: hostile | refused: no_voice | 0% | refused: hostile | refused: no_voice | 39.8 | differs |
| sm_016 | Babosa: bite, gift, slots full, recruit kin | refused: fight | refused: fight | 100% | refused: fight | refused: fight | 12.4 | ok |
| sm_017 | Zanco: run, echo, slots full, recruit send home | refused: no_voice | refused: no_voice | 100% | refused: no_voice | refused: no_voice | 33.0 | ok |
| sm_018 | Rondo: run, gift, slots full, recruit bonded nonkin | refused: slots_full | refused: slots_full | 100% | bonded | bonded | 7.1 | ok |
| sm_019 | Corona: walk, echo, slots full, recruit kin | refused: slots_full | refused: slots_full | 100% | refused: no_voice | refused: no_voice | 49.3 | ok |
| sm_020 | Rondo: bite, gift, slots full, recruit send home | refused: fight | joined | 0% | refused: fight | bonded | 17.2 | differs |

## Notes

- Bots: masher presses the first slot every tick; decent keeps the strike band, punishes recovery, dodges a visible wind-up 60% of the time after 250 ms; skilled dodges 95% after 150 ms, always punishes, retreats under 30% hp; escape runs from tick 0.
- Drops: no contact in 20 s, median fight under 3 s or over 90 s, a foe idle and still for 5 s with the player far.
- Intended tiers: Easy decent 85-95% and short; Fair 55-75%; Hard skilled 75%+, masher 35% or less, gap 40+; Must flee decent 10% or less and escape 70%+ (A194).

## Push instead of hit: before and after fix/play-1128

| | attack orders | ended with gap grown 1 m+, no damage, foe not fleeing |
|---|---|---|
| before the merge (9f35ed6b) | 44578 | 484 (1.1%) |
| after the merge (same definition) | 62782 | 1494 (2.4%) |

The fix (attack on a returning creature engages, player keep-out from wild bodies, pack in every new game) does not change this count: those cases are not in the fights of the matrix. Of the 1494, the pre-pass now explains all but **51**: roar fear (the player runs), the foe dodging or lunging out of reach, the foe strafing or stepping back. The remaining 51 are a foe that moved away on its own attack order; none showed a pushed foe (no knockback, no damage).
