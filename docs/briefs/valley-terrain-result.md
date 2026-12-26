# valley-terrain: result

Branch `world/valley-terrain`, on `ui/first-steps` (822a19c1). Brief: `valley-terrain.md`. Pictures: `docs/evidence/valley-terrain/` (left before, right
after). Owner page: `build/parts-review/valle/index.html`.

**It reads as a mountain valley now.** The weak spots are listed below.

## The five parts
| Part | Before | Now |
|---|---|---|
| Walls | a round cliff ring and 40 mesa blocks | one mountain crest, 74–122 m over the floor, 16 spurs, peaks behind. Closed on 40 of 40 seeds; the pass is the only way out |
| Inside | herd, mound and pass visible from the nest | all three hidden from the nest on 40 of 40 seeds |
| Stream | none | waterfall, past the herd, pond, past the mound, out by the pass. 0.35 m deep everywhere, so it never blocks |
| Overlook | none | (0, -103). Giant's place (5, -174) is 71 m away and 12 m lower, on a flat 16 m stage. Visible on 40 of 40 seeds |
| Rock and plants | a few plants | 14 crags with rock, stones and plants on the banks, plants in drifts. No tree, shrub or tall rock on a walked line (test) |

The pond did not move: (0, 40), 6 m. The herd is now always west and the mound always east. Before, a search placed them per seed (seed 1 had them the
other way round).

## Walking
| Leg | Before | Now | Steepest, seed 1 |
|---|---|---|---|
| nest to herd | 75 m | 75 m | 35° |
| nest to mound | 75 m | 75 m | 43° |
| nest to overlook | – | 103 m | 26° |
| overlook to giant | – | 71 m | 44° |

The body climbs 51.6°. The worst point on any leg over 40 seeds is 49° (nest to herd). 99 % of the floor can be reached.

## Pacing, 12 seeds in both orders (medians, ticks; 10 ticks = 1 s)
| | friend first, before | now | mound first, before | now |
|---|---|---|---|---|
| scout fight | 1065 | 1084 | 1065 | 1084 |
| egg back | 1105 | 1126 | 1105 | 1126 |
| friend | 2182 | 2256 | 3235 | 3396 |
| mound broken | 3576 | 3609 | 2281 | 2332 |
| second grazer | 4814 | 4662 | 4130 | 4196 |
| evolution | 6022 | 5999 | 5352 | 5521 |
| evolution inside 5400–7200 | 7 of 12 | 10 of 12 | 6 of 12 | 9 of 12 |
| deaths | 0 | 0 | 0 | 0 |

The mound was broken in all 48 runs. No limit was changed. Runs with every check green: 10 of 24 before, 15 of 24 now. The scout still carries the egg
75 m and is caught at about the same tick. The runs used the valley before the last change to the stream at the pass; seed 1 repeated on the final
valley gives the same ticks.

## Cost (software GL)
| Spot | Draws, high | Triangles, high | Draws, light | Triangles, light |
|---|---|---|---|---|
| nest | 2654 → 2674 | 7.4 → 7.6 M | 924 → 957 | 2.6 → 2.8 M |
| herd | 1501 → 965 | 7.3 → 4.9 M | 516 → 360 | 1.9 → 1.9 M |
| mound | 2841 → 3227 | 10.2 → 8.3 M | 338 → 623 | 2.2 → 2.2 M |
| overlook | 813 → 630 | 8.1 → 5.4 M | 283 → 268 | 2.5 → 2.2 M |

The mound costs more draw calls: +14 % on high, +84 % on light. Frame times are not usable: five other agents were running. Making the valley takes
about 1.6 s of CPU, was 0.7 s; it is cached after the first time.

## Numbers for the integrator
- First quest: tick 8371 `70589d78ff8dd7a9` → tick **7515 `f99ae92fac985156`**, twice the same. Own commit. `docs/STATUS.md` still has the old one.
- `CP_STAGE_VERSION` 10 → **11**. All curated scenarios re-saved; the ten on the Star map keep their world hashes. No event or snapshot number used.
- Running `first_loop_e2e` with seed 1, friend first, overwrites `after_first_loop.json` with the quest it ended on. It needs "second, step 2" back by
  hand, or the first-quest run fails. This was already so before this branch.
- `stage_setup.gd` reads herd, mound, Zanco and Garfio places from the island file on this map. `stage_nest.c` was not touched.
- `RENDER_PREP_VERSION` 5 → 6: grass no longer grows in running water. This also applies to the Star map; its look was not checked.
- `godot-heights-test` needs a warm Star terrain cache. Without one it silently tests another island and reports 6 unreached targets.

## Tests changed because the design changed
- `test_first_loop`: herd and mound must be hidden from the nest (was: visible).
- `test_first_loop_valley`: guard hidden from the nest and visible from the overlook; ring checks at 235 m (was 210); new checks for the stage, the walked
  lines, the stream, the plants.
- `check-greybox.mjs`: mountain ring instead of cliff ring, pass 14 m wide (was 12).
- `test_look_map`, `test_paint_forest`: new places, trees 26–232 m from the centre (was 93–265).
- No bot walks by fixed coordinates here; `first_loop_site_report` now uses the authored places.

## Suites
Green: `godot-test` (4952 checks), first-loop valley check (453), first-quest e2e (27), goals, first steps, social-any, play (251), actions (555),
water (45), alpha release (32), `make proof`, the 40-seed closure scan. `godot-devtools-test` failed only on the ten old scenarios; after re-saving
them that test file passes (67), and the full suite was not run again.

Red: `godot-camera-test` 1 (known). `godot-heights-test`: with a warm cache, reach is as before (1 of 20); two speed limits fail under load, one of them
also fails on the base. Not run: creature, social, verb-target and ui suites (known red, not touched here).

`make -k test` (C): all green, Star map goldens included. The two new flags have no C test of their own; the Godot valley test covers them.

## What still looks wrong
- The home hollow is still mostly grass. The ridges break it, the plants barely do.
- Painted bushes turn almost black against the light, worst on the light tier.
- From the overlook the chase camera sees the giant's body but the lip of the rise hides part of the ground in front of it. From the
  player's own eye height the feet show (tested on 40 seeds), so the cinematic camera should sit low.
- The waterfall is a thin ribbon. There is no foam or spray.
- Crag rocks are darker than the ground they stand on.

## Not verified
The owner's GPU: light, shadows, water and frame rate. The fight camera was not filmed on the slopes; the camera suite has the same single failure it had.
The new valley was only rendered on seed 1.
