# Result: water look (water-look, 2026-12-21)

Brief: `docs/briefs/water-look.md`. Branch `art/water` (worktree `cpore-wt/water`), Opus 5.5. Tracker: VAL-2 as named by the coordinator (the valley plan calls the pond work VAL-4). Not merged; nothing changes in the game unless `CPORE_WATER` is set.

## What water the game has (before this branch)
- `godot/game/island/water.gd`: the sea (one 40 km `PlaneMesh` at y = 0, line ~96) and the lakes (quads over every pond cell plus a one-cell ring, `lake_arrays`, line ~60), both with `godot/game/shaders/water.gdshader` (depth colour over the exact ground, sine normals, foam band, alpha 0.6–0.96; no refraction, no absorption, no reflection of the banks).
- `godot/game/island/rivers.gd` + `godot/game/shaders/river.gdshader`: river ribbons from the C river map. The greybox valley has none (river map all zero on seed 1).
- In the valley (greybox, seed 1; probe `build/water/probe/valley_water.gd`): the nest lake at (0, 40) m, about 12 m across, bed 35.9 m, level 44.81 m (9 m deep pit, steep walls), and a shallow marsh (about 0.5 m) around (-85, 70) m; 116 pond cells, 249 lake quads. The sea plane is 40 m below the valley floor (only seen from high ground, if at all).
- The sim knows the water (`cp_stage_water_depth`: deeper than 0.7 m blocks, shallower is wading); nothing swims or drinks.
- Lab: `godot/lab/blobs/view/view3d.gd:110` draws its pond as a flat translucent blue disc (StandardMaterial3D).

## What was built
(see the sections below; filled in at the end of the run)
