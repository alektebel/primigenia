# Brief I1-2: ground PBR layers, look weights, the valley look map, wet banks, far canopy (AL-4)

**Tracker:** AL-4. Pillar 5. Plan: `docs/plans/i1-forward-plus.md` §2.3, §2.6, §4 row 2.
**Where:** branch `look/i1-2-ground` from main after I1-1 merged, worktree `/home/diego/Desarrollo/cpore-wt/i1-2-ground`. Critical code: Sonnet 5.5 or Codex.
**Pass if:** at the 0.8 m eye the valley's meadow, forest floor and pond bank read like forest round 2 (no tiling, height-blended edges,
wet dark banks), the 150 m view shows macro variation and a canopy that is not a flat mat; ground PBR ≤ 1.5 ms GPU (ablation); heights unchanged.

## Steps (one commit each)
0. **Grey-box facts.** Print for seeds 1/7/42: `data.has_climate()`, trunk record count, `vn`, `vcell`, pond cells. Report; it decides Star vs grey-box weight sources.
1. **Textures.** `git checkout lab/forest-real-2 -- godot/labs/forest_real/assets/pbr` into a scratch path, copy the 8 ground sets
   (`grass, forest_floor, rock, moss, mud, pebbles, litter, dry_soil`, `*_ah.webp` / `*_nr.webp`) to `godot/game/textures/ground/`; build two
   `Texture2DArray` resources (ah, nr; BC7, mipmaps, 2K); add `godot/game/textures/CREDITS.md` lines and RESOURCES ids (F4, F8). Light tier never loads them.
2. **`godot/game/shaders/ground_pbr.gdshaderinc`.** Functions only (no uniforms with Terrain3D names): `gp_sample(layer, wxz, dist)` with hex detiling
   (rotation 0.15, 3 taps < 40 m, 1 beyond), dual scale x0.25 beyond 30 m, uv scale per layer from `fr_terrain.gd:6-17`; `gp_blend()` height blend with
   sharpness 0.55; `gp_macro()` (`fr_terrain.gd:67-72` colours, slope 0.8). Normal from the nr array into the terrain normal; roughness from nr.a.
3. **Look weights.** `godot/game/data/biome_looks.json` (forest, meadow recipes: 2 layers + rock each, density rules from world-look §1).
   `look_tex` RGBA8 (R forest, G meadow, B bank, A clearing), 2 m texels, 15 m blur, baked at load on a worker (cache with the island kit):
   Star from `biome_tex` + `veg_tex` (forest = jungle/dry forest or veg.R > 0.5; meadow = meadow/scrub); grey box from
   `godot/game/data/looks/greybox.look.json` (zones of plan §2.6, keep-outs exported too for brief 3). Shader warps the lookup by 5 m noise.
4. **Wire into `terrain_lit.gdshader`.** Meadow weight -> grass/dry_soil/pebbles by rules (pebbles in flow `vmaps.r`, dry soil on convex `vmaps.a`);
   forest -> forest_floor/litter/moss (moss with wetness `surface.a` and veg.A); rock/scree/sand/snow keep the photo materials of I1-1.
   Bench key `off=ground_pbr` falls back to the I1-1 albedos.
5. **Wet banks and caustics.** Copy `fr_ground_detail.gdshaderinc` as `godot/game/shaders/ground_detail.gdshaderinc` (names unchanged);
   `fr_wet(vground - level, slope, noise, 0.15, 0.6)` where `level_tex` has water; mud + pebbles dominate inside the band; `fr_bed_caustics()` on
   ground under water (depth = level - ground), sun_up from `sun_dir.y`.
6. **Far canopy.** Beyond 600 m, forest weight: crown tint and crown normal from `fr_farland.gdshader:15-54` (hue jitter, clearings,
   stand height), albedo and normal only, **no vertex change**.

## Checks
- `vhash`, `TerrainData.ground()` samples and the C world hash identical before/after (grey box and Star, seeds 1/7/42).
- Texel density printed (≥ 400 px/m within 5 m); `tools/look` tiling score at three eye presets in the valley (nest, valley-grass, pond bank)
  ≤ the lab's round-2 values (0.079 / 0.176 / 0.084) or explained.
- Popping: 30-frame dolly across the 30 m dual-scale and 40 m tap bands, max per-frame luminance change < 0.06.
- Light tier unchanged (stills diff); software-GL frame ratio of the lit path ≤ 1.15 vs I1-1.
- Stills JPG in `docs/evidence/i1/step2/` (lit path on Compatibility, layout only).

## What the owner checks on the RTX
`make godot`, play the valley: eye 0.8 m on the home meadow, at the forest edge on the ring slope, at the pond bank; then camera up to ~150 m over the
valley. Then `make bench BENCH_TIER=high BENCH_ABLATE=1` -> the `ground_pbr` row. Say what reads wrong (tiling, colour, banks, far canopy).

## Rules
As I1-1 (software GL, Dummy audio, timeout, nice, no installs, no pushes, pid-only kills, no `core/`/`visual_terrain.cpp`/desc changes, WIP commits).
Texture files come from the lab branch, already recorded in RESOURCES F8; no new downloads unless listed there first.
