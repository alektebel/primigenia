# Brief painted-3: painted ground, paths, banks, rock and cliffs for the valley (PW-3, AL-4)

**Tracker:** PW-3 "Painted valley ground and rock" (new row, plan §8) and AL-4. Pillars 5 and 4.
Plan: `docs/plans/painted-world.md` §4.2, §4.3, §6 rows 2 and 5. Replaces I1-2 and the props of I1-3 (keeps their look map, keep-outs and streaming model).
**Where:** branch `look/painted-3-ground` from main after painted-2 is merged, worktree `/home/diego/Desarrollo/cpore-wt/painted-3-ground`.
Critical code (terrain shader): Sonnet 5.5 or Codex.
**Pass if:** on the RTX, at the 0.8 m eye and from the crest, meadow, forest floor, paths, pond bank and the cliff ring look painted (flat colour, brush-edged
zones, rock in flat planes with a few cracks); the pass, the ledge and the far needle read as before; `ground` ≤ 0.4 ms and `props` ≤ 0.3 ms GPU;
no texture array is loaded; heights unchanged.

## Steps (one commit each)
1. **Look weights.** `look_tex` RGBA8 (R forest, G meadow, B bank / wet, A dirt path and clearing), ~2 m texels, blurred 15 m (I1 §2.3). Grey box: baked from
   `godot/game/data/looks/greybox.look.json`, extended from painted-1 with meadow floors, bank (pond at (0, 40) r 6 m + 3 m, sinkhole rim), dirt paths
   (nest → each hollow → pass, width 2.5 m) and the clearing line. Star massif: baked from `biome_tex` + `veg_tex`. Recipes in `godot/game/data/biome_looks.json`
   (zone → colours), meadow and forest only.
2. **`paint_ground_albedo(xz)`** in `paint_ground.gdshaderinc`: zone colours (meadow from painted-2; forest floor `#5C7A4E` with needle patches `#8A7A52`;
   dirt `#E7CD93`, lip `#C9B77E`; bank mud `#8C7A5A`), **painted edges** (border warped 1.5 m, two steps 0.4 m apart), wet band (x 0.75 and bluer for 0.4 m above
   the waterline, the `fr_wet` rule with `level_tex`). Grass (painted-2) switches its root colour to this function and thins by zone.
3. **Stroke map:** a 512² R8 texture of directional dabs generated at load, one tap, world scale 3 m, ±5 % value, oriented down the slope. This is the only ground texture.
4. **Rock on the painted path** (`paint_rock.gdshaderinc`, used where `terrain_lit` calls `rock_sample()` today): facet normal from 3D cellular noise
   (cells 2-6 m, two scales, tilt ≤ 18°), `paint_light` row "Rock" (softness 0.03), crack lines on cell borders (3-6 cm within 40 m, faded by `fwidth`),
   valley rock ramp `#E6DDD1` / `#BBB5AD` / `#8F9089`, scree as flat colour with darker dabs. Strata through the existing `rock_mapping.gdshaderinc`: one
   flat colour per stratum from a 5-step ramp, dark line under ledges, light line on top edges, varnish strokes. `rock_photo.gdshaderinc` is not included on the painted path.
5. **Far canopy:** connect painted-1's `forest_tops()` to the forest weight beyond 800 m (albedo and normal only, no vertex move).
6. **Props:** `godot/game/island/ground_scatter.gd` after the lab's streaming model (`fr_veg.gd`, worker threads, one chunk per frame, 64 m chunks, radius 60 m):
   painted rocks (3 flat-shaded lump meshes, sunk 20-40 %, 1 per 20-60 m² on dirt and banks, 1 per 150 m² in the meadow), fallen cones under P1, the fungi
   recipes on the forest floor. `prop_paint.gdshader` (rock row, contact darkening over 25 cm). **Placement rules of I1-3 unchanged:** ≤ 0.45 m tall on
   walkable ground, taller only on slopes > 35°, keep-outs and `StageSetup.trunk_free` margins respected. No decals, no downloaded models.
7. **Light tier and evidence:** same shaders; cracks off beyond 20 m, props to 30 m. Stills: eye 0.8 m on meadow, path, forest floor, pond bank, cliff foot;
   crest view; aerial 150 m. JPG in `docs/evidence/painted/ground/`.

## Checks
- `vhash` and the C world hash equal before and after; feet and camera heights unchanged (I1's assertion).
- Added textures ≤ 1 MB; `rock_photo` textures not loaded on the painted path (VRAM row of the bench falls vs I1-1).
- Palette by pixel: path, meadow, forest floor, rock light / mid / shade within ΔE ≤ 8 at midday.
- Tiling score (`tools/look/score.py tiling`) at eye and 30 m not worse than main; popping dolly along a cliff through two terrain LOD switches < 0.06 (facets must not swim).
- A test: no prop in a keep-out, none > 0.45 m on walkable cells (seeds 1 / 7 / 42). FL1 framing green; needle and hollow markers unoccluded and ≥ 0.18 luminance contrast against the sky.
- `make godot-test`, `first_loop` e2e green in both looks; software-GL frame ratio ≤ 1.10.

## What the owner checks on the RTX
Walk nest → path → forest edge → pond bank → pass at the creature's eye, then look back from the crest: brush-edged paths, flat planes on the cliffs,
nothing photographic left, nothing blocking the way. Bench: `ground`, `props` rows, VRAM.

## Rules
As painted-1. No change to `core/`, `godot/extension/visual_terrain.cpp`, heights, descs, event ids or snapshots.
