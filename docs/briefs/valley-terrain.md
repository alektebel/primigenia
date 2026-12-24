# Brief: the start valley becomes a mountain valley (A257)

Pillar: a world worth walking into (`docs/VISION.md`). Owner, 2026-12-22: "make some mountain terrain instead of mesas", "but inside the mountains still",
"yes to the terrain proposal, and add the giant". Tracker test it advances: the prologue valley look (VAL-1..3).

![plan](../evidence/valley-terrain/plan.jpg)

Contours every 2 m on the floor, 10 m on the walls. Green line: you can see it. Red line: the land hides it. Seed 1.

## What changes
1. **Walls.** One closed mountain crest 74–122 m over the floor, 16 spurs, scree, ten far peaks. No cliff ring.
2. **Relief.** A ridge between nest and herd, one between nest and mound, a rise before the pass, knolls to the south, a deep dell for the mound.
3. **Stream.** Falls off the west wall, passes the herd, goes through the gap in the ridge to the pond, and leaves by the mound and the pass. The
   floor drains out through the pass; a closed valley would fill with water.
4. **Overlook** at (0, -103), 71 m from the giant's place (5, -174), 12 m above it. The stage is flat for 16 m.
5. **Rock and plants.** 14 crags, rock pieces at the foot of the walls, stones and reeds on the stream, drifts of different plants on the floor.

## Legs (straight line, seed 1)
| leg | before | after | steepest point after |
|---|---|---|---|
| nest to herd | 75 m | 75 m | 35° |
| nest to mound | 75 m | 75 m | 43° |
| nest to overlook | none | 103 m | 26° |
| overlook to giant | none | 71 m | 33° |
| nest to pass | 174 m | 174 m | 33° |

The body climbs 51.6°. Worst of seeds 1, 7, 42 on any walked line: 47.2°. The herd and mound are now the same places on every seed (herd west, mound
east); before, a search picked them per seed.

## How it is built
Source: `data/islands/greybox.island.json`, packed to `.isl`, read by the C core. Two new feature flags: `over` (a range that stands on a plateau) and
`river` (a channel that carries a wadeable stream, 0.35 m). Other islands keep their bytes.

## Proof
`test_first_loop_valley.gd` (closed valley, hidden places, overlook, stage, walked lines, stream depth), 40-seed closure scan, first-loop pacing over
12 seeds and 2 orders, stills in `docs/evidence/valley-terrain/`.
