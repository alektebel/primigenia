# Every river ends (A125, brief docs/briefs/river-test.md)

Test: `tests/test_rivers.c` (`make river-test` gating, in `make test`; `make river-island` on the real island, NOT in `make test` because the island fails it).
Nothing in `core/`, the frozen island or `star_massif.island.json` was changed.

## Where rivers live
- Authored: none. The 28 features of `data/islands/star_massif.island.json` include 15 `channel`s and every one has `"river": 0` (the flag is only the valley/sea-mouth shape, `CP_ISL_F_RIVER`, island.h:94, island_desc.c:330).
- Computed (what exists): `flow_accum` (core/src/terrain.c:863), `carve_rivers` (:1548, drainage area >= 30,000 m2 is a stream, 150,000 shallow, 1,500,000 deep, :1524), `river_water` (:1590). `CpTerrain.river` = class (bits 0-1) + D8 receiver + 1 (bits 2-5); water level (`ws->scratch`) = bed + 0.35 / 0.6 / 1.2 m. `river_water` skips cells with height <= 0.5 m or filled by more than 0.3 m.
- What the player sees: ribbons from `godot/game/island/rivers.gd` (chains of river cells along the receiver bits, chains of < 3 cells dropped), at the water level. What the sim sees as water: `cp_stage_water_depth` (stage_world.c:205): height <= 0, or level - height > 0.5 m. Streams (0.35 m) are drawn but dry for the sim (4,172 of 6,526 river cells on seed 1).

## Result on the shipped island (n 1536, cell 2.34 m, seeds 1, 7, 42): FAILS, all three seeds
| seed | river cells | UPHILL | PIT | GAP | undrawn cells | reach sea/mouth | end in lake (>= 9 cells) |
|---|---|---|---|---|---|---|---|
| 1 | 6526 | 245 | 970 | 184 | 1028 | 4 + 22 | 103 |
| 7 | 6148 | 210 | 932 | 159 | 996 | 2 + 21 | 133 |
| 42 | 6357 | 232 | 965 | 156 | 1054 | 1 + 21 | 133 |
No LOOP, OFFMAP, BLOCKED, NOWATER or CHAIN_END anywhere. Longest unbroken river: 242 / 303 / 331 cells (570 to 780 m). About 1,300 river fragments per seed start at a source; only 27 to 30 end in the sea, the other ~1,200 end in a hollow or on dry land.
First failing cell of each kind (m from the island centre) is printed by the test, e.g. seed 1: UPHILL (153.5, -934.0), PIT (-146.5, -1016.0), GAP (-181.6, -985.5).

What the failures are (seed 1, same on the others):
- PIT / GAP: a river reaches a hollow that the router fills (priority flood) by 0.3 to 0.5 m (river_water refuses to mark it as river above 0.3 m, the sim refuses to call it water below 0.5 m) or by more than 0.5 m but over fewer than 9 cells (836 tiny ponds, 1 to 8 cells, depths up to 2 m). Water then disappears, the next river begins further downstream. Rivers are chains of dashes. Even a deep river (class 3, seed 1, about (+549, +625) m) stops on dry land before the sea.
- UPHILL: bed rises downstream by up to 0.26 to 0.29 m. Cause: the router passes a filled hollow of up to 0.3 m, and river_water marks it as river with the water surface at bed + class depth, so the surface climbs. The bound is exact: step <= fill depth <= 0.3 m. Tolerance used by the test: 4% of a cell = 0.094 m (the router's own `route_jitter`, terrain.c:821). Only 0.1 to 0.3 m steps fail; none above 0.3 m. The water surface also steps up at every class change (stream 0.35 to shallow 0.6 to deep 1.2 m, up to 0.93 m seen); not counted as a failure, noted as a risk.
- UNDRAWN: river cells not drawn by rivers.gd because the chain they are in has < 3 cells and does not touch a drawn chain.

Tolerances (all in the test header): uphill 4% of a cell; mouth = height 0 to 0.5 m within 6 cells (14 m) of the sea (flat beach apron); lake = standing water (level - height > 0.5 m) connected over >= 9 cells (50 m2). A smaller lake threshold would pass many PIT cases; at 1 cell it would pass all ponded ends, but a 1-cell hole 2 m deep is a pit, not a lake.

## Pictures (seed 1; red = PIT, yellow = GAP, orange = UPHILL)
- `seed1-topdown.jpg` whole island, every failing cell.
- `seed1-zoom-north-forest.jpg` and `seed1-zoom-delta-deep-river.jpg` zooms (5 px per cell). The second shows the main deep (dark blue) river ending in a red PIT on dry land, short of the sea.
- `seed1-ground-delta-deep-uphill-fragment.jpg` ground view (software GL, `godot/game/tests/river_end_shots.gd`), camera at (549.6, 590) m looking south at the deep river near an UPHILL cell: the ribbon is cut in pieces and stops.

## Not verified
- The other ground views of the script (`pit_east_shallow_end`, `gap_east`, `uphill_delta_shallow`) did not frame the water (forest canopy or camera behind a ridge), so they are not committed. The forest views of the first tries show jungle over the rivers.
- The ribbons were not compared pixel by pixel to the test's chains: `rivers.gd` was re-implemented in C from reading it, not run.
- Seeds other than 1, 7, 42 and sizes other than 1536 (n 512 is faster but was not run on the island).
- `cp_stage_water_depth` was not called; its rule (height <= 0 or level - height > 0.5 m) was copied.
