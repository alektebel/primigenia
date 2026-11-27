# WL-T1 tree style lab — 2026-11-27

Branch `lab/tree-style`, brief `docs/briefs/tree-style.md`, A179, vision pillar 5. **Not owner-passed.** Rendered and reworked toward the reel (see below).

Read both owner reference JPGs in the worktree root and the round-2 forest evidence. `docs/VISION.md` is absent from this branch; read `/home/diego/Desarrollo/cpore/docs/VISION.md` instead. Reference pixels remain ignored, and no reference-derived comparison images have been created or staged.

## What is implemented

- `ts_meshes.gd`: seeded unit-height pine (8 near / 6 mid clumps), broadleaf (7 clumps, 4 branches), bush (5 clumps). Smooth clump cores plus alpha-cut cards; normals transfer 75% toward the whole crown and 25% toward the blob normal. Procedural 128×128 scalloped broadleaf and radial needle-fan textures, generated in memory with mipmaps. All numbers are art starting values for WL-T1, based on the brief/reference, not gameplay constants.
- `ts_foliage.gdshader`, `ts_bark.gdshaderinc`, `ts_lighting.gdshaderinc`: soft three-band custom `light()`, teal shade / warm lit ramp, warm grazing rim, painted vertical bark stripes and crevices, per-instance hue and blue distance haze. One mesh surface combines bark and leaves to preserve batch counts. `ts_bark.gdshader` also exposes the shared bark function standalone. C uses B geometry/normals with natural colours and the lab's existing scanned bark albedo/normal maps.
- `ts_veg.gd`: inherits A's deterministic scatter and streaming. Meshes swap in existing MultiMeshes, retaining original buffers, custom AABBs, shadow modes and LOD distances. Shrubs swap too; ferns, terrain, water, flowers and props retain the round-2 setup. G changes the existing grass's root/tip palette, without changing density or streaming cost.
- `ts_play.tscn` / `ts_play.gd`: separate entry scene, default B. T cycles A/B/C; G switches grass A/B; 1–8 retain the round-2 presets, 9 selects a clear pine-dominated eye view at 0.8 m, 0 selects an aerial valley-forest view at 65 m. Y changes time, V toggles vegetation, F3 shows statistics. Far-ring geometry also retains its original nodes and switches between original and painted materials.
- `fl_play.gd` changes only through a vegetation factory hook; its original entry scene still creates FRVeg and retains its original controls.
- `ts_shoot.gd` / `ts_run.sh`: settle all streams with rendering disabled, then capture every preset in A/B/C, with shader time frozen and grass A held constant. Save 30 JPGs and per-view rendered metrics including draw calls, primitives, renderer and camera. `ts_compare.py` creates reference/ours and A/B/C sheets **outside the repository only**.

## Structural evidence (not rendered performance)

`structural-check.log` is an actual headless run using Godot 4.7.2: **122,498 structural checks, 0 failures**. It checks seeded repeatability, finite unit normals, every replacement mesh's triangle/surface budget, all 256 scatter buffers, all 10 camera heights, streaming through all presets, live T switches, far-ring material restoration, and grass restoration.

Trees: **18,494**, identical A/B/C instance buffers. Five variant counts: **2,477 / 2,533 / 2,540 pines; 5,458 / 5,486 broadleaf**.

| Mesh | A triangles near / mid / far | B and C triangles near / mid / far |
|---|---:|---:|
| Pine (each variant) | 990 / 175 / 21 | 940 / 156 / 6 |
| Broadleaf (each variant) | 2,588 / 428 / 76 | 940 / 296 / 6 |
| Shrubs (five source variants) | 2,385 / 2,134 / 1,790 / 1,978 / 3,229 | 192 each |

Across every tree and **all three resident LOD meshes**, A = **42,793,148 triangles**, B/C = **21,912,548** (51.2% of A). These are geometry inventory totals, **not triangles drawn in a frame**. Every replacement keeps one surface, so batch slots do not increase; actual rendered draw calls and alpha/shadow cost remain unmeasured. This does not prove a frame-time or RTX budget.

## Rendered evidence (software GL, 960x540, Compatibility, full density)

Capture works: `ts_shoot.gd` now settles by driving the streamer by hand (`veg._process`) with rendering idle, about 2 s, instead of waiting on frames that cost seconds each. Stills: `A|B|C_preset09.jpg` (eye 0.8 m under pines) and `A|B|C_preset10.jpg` (the "0" aerial), grass B on B and C, plus `abc-sheet-presets-9-10.jpg` and `metrics.json`. Wall time for the six stills is about 3 minutes.

| View | A prims | B prims | C prims | draw calls A/B/C |
|---|---:|---:|---:|---|
| 9 eye | 27.4 M | 18.8 M | 18.8 M | 2533 each |
| 10 aerial | 36.8 M | 22.5 M | 22.5 M | 2467 each |

Triangles per mesh, B and C vs A: pine 918 / 152 / 6 vs 990 / 175 / 21; broadleaf 1304 / 380 / 6 vs 2588 / 428 / 76. B is at or below A at every LOD.

### Reference rework (owner, 2026-11-27: "I dont like the leaves and the grass is different")
- Crowns: smooth solid clumps carry three flat values (lit, mid, teal shade) with soft crown normals. All detail is small pointed leaf-tip cards that stand out of the clump, so they show only at the outline and vanish inside (same normal, same bands). A darker band sits just inside the outline (soft normal turning from the eye).
- Pines: tiers of drooping and upright star-burst needle fans (line needles from a hub) around small dark cores.
- Light: `ts_lighting.gdshaderinc` returns the colour itself (ALBEDO 1, ambient off, ATTENUATION barely used on foliage so tip cards do not speckle the crown).
- Grass B: one continuous carpet. `ts_ground.gdshader` (generated by `tools/ts_gen_ground.py`) replaces Terrain3D's textures with the painted colour from `ts_carpet.gdshaderinc` (broad light/dark bands, brush streaks near the camera); blades (`ts_grass.gdshader`) take their root colour from the same function, lift to a sun-bleached tip, and are taller and wider near the camera. PBR clutter is hidden on the carpet.
- `ts_sheet.sh` renders a single-tree sheet in seconds for shape work.

## Resume the evidence work (software GL only)

From the worktree root, in an environment that permits Xvfb sockets:

```bash
godot/labs/forest_real/ts_run.sh "$PWD/docs/evidence/tree-style"
python3 godot/labs/forest_real/ts_compare.py \
  docs/evidence/tree-style ref-trees.jpg ref-meadow.jpg /tmp/tree-style-comparisons
```

The capture defaults to 960×540 and the full round-2 vegetation density; `RES=1280x720` and `TMO=3600` can increase resolution/time. Optional preset IDs follow the output directory. Inspect **every one of the 30 stills** beside its reference before declaring the brief complete; tune B, then recapture affected views/styles. Inspect `metrics.json` for every preset's B≤A draw-call/primitive gate. Do not commit the `/tmp` comparison sheets or either root reference JPG.

Structural check:

```bash
XDG_DATA_HOME=/tmp/cpore-ts-data LIBGL_ALWAYS_SOFTWARE=1 timeout 60 nice -n 10 \
  godot --headless --audio-driver Dummy --rendering-driver opengl3 \
  --path godot/labs/forest_real --check-only --script res://ts_verify.gd
XDG_DATA_HOME=/tmp/cpore-ts-data LIBGL_ALWAYS_SOFTWARE=1 timeout 240 nice -n 10 \
  godot --headless --audio-driver Dummy --rendering-driver opengl3 \
  --path godot/labs/forest_real --script res://ts_verify.gd
```

No commit, push or merge was made. Main is 27 commits ahead of this task's base at handoff (`HEAD ac48dd36`, local main `eb6bc963`); Claude/Sonnet must integrate main, commit the requested steps and rerun checks before asking for review. WL-T1 stays pending owner selection/Passed.

## Owner's RTX command (owner runs this; agents use software GL)

```bash
FR_PRESET=9 godot --path godot/labs/forest_real --rendering-method forward_plus res://ts_play.tscn
```

T = A/B/C, G = grass, 9 = under pines, 0 = aerial, F3 = measured renderer statistics.
