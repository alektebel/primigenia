# Fight matrix pre-pass (LL-2)

Made by `make fight-matrix` (apps/fight_matrix.c) on the C stage world: 40 seeds per bot, 4 bots (masher, decent, skilled, escape), 31 s on the CPU. Same orders as the arenas (standing ATTACK, face-off headings, dodges), no Godot. Scenarios: `data/fight-matrix/scenarios.json`. Machine-readable: `prepass.json`.

## Summary

- Fight scenarios: **45** (26 run on the C core, **19 need C** and are skipped, 40 carry a STAND-IN).
- Dropped by the filters (never reach the owner): **0** of 26.
- Tier mismatches among the 26 kept: **22**. A mismatch is reported, not tuned.
- **"Attack pushes the foe away instead of hitting"** (an attack order of the masher, decent or skilled bot that ends with the gap grown by 1 m or more and no damage dealt): **0 of 26** runnable fight scenarios show it in at least 10% of the runs; 21 of 44578 attack orders (0.0%) end that way, in 20 of 3120 runs (0.6%). Cause by displacement: the foe moved away 20, the player moved away 0, overshoot or other 1. A further 1113 orders also ended with the gap grown and no damage, but the foe was fleeing on its own order (chase-downs): not counted. Explained, not counted: 272 ended with the player feared by a roar (the control move working) 158 with the foe dodging or lunging out of reach (a miss) and 33 with the foe strafing or stepping back (face-off spacing, hurt retreat).
- Social scenarios: **20**; pass condition met in all seeds: 14; dropped: 2; result differs from the intended one: **4**.

## Fight scenarios

| id | title | intended | measured | decent | skilled | masher | gap | escape | median s | push % runs | status | tier check |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| fm_001 | Prologue: raider scout with your 2 siblings | easy | easy | 100% | 100% | 100% | 0 | 100% | 4.6 | 0% | ok | decent win 100% (easy 85-95) |
| fm_002 | Prologue: Garfio alone | hard | must_flee | 0% | 40% | 0% | 40 | 100% | 6.9 | 0% | ok | skilled win 40% (hard needs 75+) |
| si_003 | **STAND-IN** Prologue: Garfio with one friend | fair | easy | 98% | 98% | 68% | 30 | 100% | 6.6 | 0% | ok | decent win 98% (fair 55-75) |
| si_004 | **STAND-IN** Prologue: the giant at the pass, straight fight | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 15.3 | 0% | ok | ok |
| fm_005 | Big v small chase-down | easy | easy | 92% | 92% | 100% | -8 | 100% | 71.3 | 0% | ok | median fight 71 s (easy up to 25 s) |
| si_006 | **STAND-IN** Pack v giant, straight (stands in for the pit) | hard | none | 35% | 40% | 48% | -8 | 100% | 18.8 | 2% | ok | skilled win 40% (hard needs 75+); masher win 48% (hard needs 35 or less); skill gap -8 points (hard needs 40+) |
| si_007 | **STAND-IN** 1 v pack, ambush, small v big, ojal, roar | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_008 | **STAND-IN** 1 v pack, face-off, big v small, defender, spit | hard | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_009 | **STAND-IN** pack v 1, chase-down, big v small, support, volley | easy | easy | 100% | 92% | 100% | -8 | 100% | 44.9 | 0% | ok | decent win 100% (easy 85-95); median fight 45 s (easy up to 25 s) |
| si_010 | **STAND-IN** pack v pack, escape, small v big, thrower, volley | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_011 | **STAND-IN** 1 v pack, chase-down, equal, spitter, horn | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| fm_012 | pack v pack, ambush, big v small, melee, horn | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_013 | **STAND-IN** pack v 1, escape, equal, defender, roar | hard | hard | 78% | 75% | 18% | 58 | 100% | 6.2 | 0% | ok | ok |
| si_014 | **STAND-IN** pack v pack, face-off, small v big, support, flame | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_015 | **STAND-IN** 1v1, chase-down, small v big, spitter, spit | easy | easy | 100% | 100% | 95% | 5 | 100% | 68.5 | 0% | ok | decent win 100% (easy 85-95); median fight 68 s (easy up to 25 s) |
| si_016 | **STAND-IN** pack v pack, ambush, equal, ojal, spit | hard | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_017 | **STAND-IN** 1v1, face-off, big v small, thrower, roar | fair | easy | 100% | 100% | 100% | 0 | 100% | 5.3 | 0% | ok | decent win 100% (fair 55-75) |
| fm_018 | 1 v pack, escape, small v big, melee, flame | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_019 | **STAND-IN** pack v pack, chase-down, big v small, spitter, starter | easy | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_020 | **STAND-IN** 1v1, escape, small v big, defender, horn | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 4.2 | 0% | ok | ok |
| si_021 | **STAND-IN** 1v1, ambush, big v small, ojal, flame | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_022 | **STAND-IN** pack v 1, ambush, small v big, ojal, starter | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_023 | **STAND-IN** pack v giant, ambush, giant, giant, volley | fair | none | 48% | 35% | 15% | 20 | 100% | 18.4 | 3% | ok | decent win 48% (fair 55-75) |
| si_024 | **STAND-IN** 1 v pack, escape, equal, thrower, starter | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_025 | **STAND-IN** pack v 1, chase-down, equal, spitter, flame | easy | easy | 100% | 100% | 100% | 0 | 100% | 65.4 | 0% | ok | decent win 100% (easy 85-95); median fight 65 s (easy up to 25 s) |
| si_026 | **STAND-IN** 1 v pack, face-off, equal, support, volley | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_027 | **STAND-IN** pack v 1, face-off, small v big, thrower, horn | fair | none | 80% | 95% | 98% | -2 | 100% | 8.9 | 2% | ok | decent win 80% (fair 55-75) |
| si_028 | **STAND-IN** 1v1, escape, giant, giant, spit | must_flee | must_flee | 0% | 0% | 0% | 0 | 100% | 7.7 | 0% | ok | ok |
| si_029 | **STAND-IN** pack v pack, chase-down, big v small, support, roar | easy | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_030 | **STAND-IN** 1v1, face-off, equal, spitter, volley | easy | easy | 100% | 100% | 100% | 0 | 100% | 60.7 | 0% | ok | decent win 100% (easy 85-95); median fight 61 s (easy up to 25 s) |
| si_031 | **STAND-IN** pack v giant, face-off, giant, giant, roar | fair | none | 35% | 38% | 48% | -10 | 100% | 19.0 | 1% | ok | decent win 35% (fair 55-75) |
| si_032 | **STAND-IN** pack v pack, escape, equal, defender, starter | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_033 | **STAND-IN** 1v1, chase-down, equal, support, starter | easy | easy | 95% | 52% | 100% | -48 | 100% | 72.9 | 0% | ok | median fight 73 s (easy up to 25 s) |
| si_034 | **STAND-IN** pack v 1, face-off, equal, thrower, spit | easy | easy | 100% | 100% | 95% | 5 | 100% | 5.5 | 0% | ok | decent win 100% (easy 85-95) |
| si_035 | **STAND-IN** pack v giant, face-off, giant, giant, flame | fair | none | 35% | 38% | 48% | -10 | 100% | 19.0 | 1% | ok | decent win 35% (fair 55-75) |
| si_036 | **STAND-IN** pack v giant, ambush, giant, giant, horn | fair | none | 45% | 35% | 15% | 20 | 100% | 18.1 | 4% | ok | decent win 45% (fair 55-75) |
| si_037 | **STAND-IN** 1v1, face-off, small v big, defender, volley | hard | must_flee | 0% | 0% | 0% | 0 | 100% | 8.6 | 0% | ok | skilled win 0% (hard needs 75+); skill gap 0 points (hard needs 40+) |
| si_038 | **STAND-IN** pack v pack, face-off, big v small, support, spit | easy | - | - | - | - | - | - | - | - | **needs C** | needs C: 2 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_039 | **STAND-IN** pack v 1, face-off, big v small, thrower, flame | easy | easy | 100% | 100% | 100% | 0 | 100% | 4.5 | 0% | ok | decent win 100% (easy 85-95) |
| si_040 | **STAND-IN** 1 v pack, chase-down, small v big, support, horn | fair | - | - | - | - | - | - | - | - | **needs C** | needs C: 3 wild fighters at once (the C fight takes one wild fighter, stage_world.c fight()) |
| si_041 | **STAND-IN** 1v1, face-off, big v small, defender, flame | fair | easy | 100% | 100% | 100% | 0 | 100% | 6.0 | 0% | ok | decent win 100% (fair 55-75) |
| si_042 | **STAND-IN** 1 v pack, ambush, equal, ojal, horn | must_flee | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_043 | **STAND-IN** pack v 1, face-off, small v big, spitter, roar | easy | easy | 100% | 100% | 95% | 5 | 100% | 61.6 | 0% | ok | decent win 100% (easy 85-95); median fight 62 s (easy up to 25 s) |
| si_044 | **STAND-IN** 1v1, ambush, small v big, ojal, volley | hard | - | - | - | - | - | - | - | - | **needs C** | needs C: four wild fighters at once: the C fight takes one wild fighter (stage_world.c fight()) |
| si_045 | **STAND-IN** pack v giant, ambush, giant, giant, spit | fair | none | 48% | 35% | 15% | 20 | 100% | 18.4 | 3% | ok | decent win 48% (fair 55-75) |

## Distances, hits and tells (decent bot)

| id | mean gap m | min gap m | hits given | hits taken | wind-ups | wind-up ticks | faced % | visible % |
|---|---|---|---|---|---|---|---|---|
| fm_001 | 4.61 | -0.09 | 1.20 | 0.82 | 83 | 3.2 | 82 | 82 |
| fm_002 | 2.10 | 0.01 | 4.45 | 5.70 | 237 | 3.0 | 85 | 85 |
| si_003 | 3.08 | -0.00 | 3.52 | 2.83 | 174 | 3.0 | 77 | 77 |
| si_004 | 0.86 | -0.00 | 7.92 | 6.08 | 316 | 3.7 | 92 | 92 |
| fm_005 | 8.58 | -0.23 | 1.93 | 2.00 | 80 | 3.0 | 50 | 50 |
| si_006 | 1.21 | -0.25 | 10.97 | 5.03 | 403 | 3.7 | 96 | 96 |
| si_009 | 8.64 | -0.20 | 0.50 | 0.90 | 36 | 6.0 | 0 | 0 |
| si_013 | 3.45 | -0.40 | 3.15 | 1.43 | 167 | 3.1 | 93 | 93 |
| si_015 | 10.88 | -1.45 | 8.00 | 1.20 | 156 | 6.0 | 100 | 100 |
| si_017 | 2.71 | -0.00 | 2.52 | 2.62 | 133 | 3.2 | 95 | 95 |
| si_020 | 1.73 | -0.00 | 2.08 | 2.62 | 125 | 3.4 | 90 | 90 |
| si_023 | 0.95 | -0.22 | 10.88 | 4.85 | 406 | 3.7 | 95 | 95 |
| si_025 | 11.29 | -0.13 | 2.10 | 0.03 | 41 | 6.0 | 98 | 98 |
| si_027 | 2.20 | -0.19 | 6.70 | 2.95 | 278 | 3.4 | 92 | 92 |
| si_028 | 0.93 | -0.00 | 2.95 | 2.62 | 144 | 4.5 | 74 | 74 |
| si_030 | 11.08 | -0.19 | 3.00 | 0.15 | 89 | 6.0 | 100 | 100 |
| si_031 | 1.18 | -0.25 | 10.95 | 5.05 | 404 | 3.7 | 96 | 96 |
| si_033 | 9.06 | -0.13 | 2.92 | 3.38 | 198 | 6.0 | 15 | 15 |
| si_034 | 3.68 | -0.12 | 2.27 | 1.07 | 133 | 3.1 | 89 | 89 |
| si_035 | 1.18 | -0.25 | 10.95 | 5.05 | 404 | 3.7 | 96 | 96 |
| si_036 | 0.98 | -0.22 | 10.78 | 4.92 | 404 | 3.7 | 95 | 95 |
| si_037 | 1.71 | -0.00 | 5.45 | 5.92 | 281 | 3.4 | 92 | 92 |
| si_039 | 4.81 | -0.16 | 0.97 | 0.93 | 77 | 3.2 | 84 | 84 |
| si_041 | 2.45 | -0.00 | 3.50 | 3.60 | 173 | 3.1 | 96 | 96 |
| si_043 | 11.71 | -1.41 | 4.60 | 0.03 | 82 | 6.0 | 100 | 100 |
| si_045 | 0.95 | -0.22 | 10.88 | 4.85 | 406 | 3.7 | 95 | 95 |

## Push instead of hit, per scenario (masher, decent, skilled)

| id | attack orders | ended with no damage and the gap grown 1 m+ | foe moved away | player moved away | overshoot | runs with it | foe was fleeing (not counted) |
|---|---|---|---|---|---|---|---|
| fm_001 | 597 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| fm_002 | 1159 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_003 | 1036 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_004 | 1993 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| fm_005 | 2852 | 0 | 0 | 0 | 0 | 0 of 120 | 239 |
| si_006 | 2466 | 3 | 2 | 0 | 1 | 3 of 120 | 0 |
| si_009 | 1708 | 0 | 0 | 0 | 0 | 0 of 120 | 154 |
| si_013 | 859 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_015 | 3061 | 0 | 0 | 0 | 0 | 0 of 120 | 111 |
| si_017 | 771 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_020 | 822 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_023 | 2301 | 4 | 4 | 0 | 0 | 4 of 120 | 0 |
| si_025 | 1570 | 0 | 0 | 0 | 0 | 0 of 120 | 120 |
| si_027 | 1649 | 3 | 3 | 0 | 0 | 2 of 120 | 0 |
| si_028 | 1187 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_030 | 1779 | 0 | 0 | 0 | 0 | 0 of 120 | 107 |
| si_031 | 2475 | 1 | 1 | 0 | 0 | 1 of 120 | 0 |
| si_033 | 2857 | 0 | 0 | 0 | 0 | 0 of 120 | 99 |
| si_034 | 847 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_035 | 2475 | 1 | 1 | 0 | 0 | 1 of 120 | 0 |
| si_036 | 2309 | 5 | 5 | 0 | 0 | 5 of 120 | 0 |
| si_037 | 1501 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_039 | 605 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_041 | 946 | 0 | 0 | 0 | 0 | 0 of 120 | 0 |
| si_043 | 2452 | 0 | 0 | 0 | 0 | 0 of 120 | 283 |
| si_045 | 2301 | 4 | 4 | 0 | 0 | 4 of 120 | 0 |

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
| after the merge (same definition) | 44578 | 484 (1.1%) |

The fix (attack on a returning creature engages, player keep-out from wild bodies, pack in every new game) does not change this count: those cases are not in the fights of the matrix. Of the 484, the pre-pass now explains all but **21**: roar fear (the player runs), the foe dodging or lunging out of reach, the foe strafing or stepping back. The remaining 21 are a foe that moved away on its own attack order; none showed a pushed foe (no knockback, no damage).
