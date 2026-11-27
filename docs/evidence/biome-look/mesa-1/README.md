# WL-B1: mesa and canyon, round 1 (A172)

**Implementation present, visual verification blocked; NOT owner-passed.** Branch `lab/biome-look-1`, 2026-11-27.
Brief: `docs/briefs/biome-look-1.md`; plan: `docs/plans/world-look.md` §§1, 3.4, 4. No `godot/game/`, `core/`, add-on source or forest scene edits.
All new dimensions, scatter densities, colours and lighting values are **starting values for WL-B1**. Generator constants cite the source below.

The sandbox denies local display sockets. Two software-GL/Xvfb attempts failed before creating a viewport:
`_XSERVTransSocketCreateListener: failed to bind listener`, `Cannot establish any listening sockets`, then `X11 Display is not available`.
No Godot JPG, render-frame time, draw-call count, texture-memory reading, tiling score or popping pass is claimed.
The four JPGs here are explicitly labelled **CPU height diagnostics**, all opened and inspected; they are not the requested rendered stills.

## What is implemented

0. Offline assets: extracted Rock022, Ground108, Ground079S and Gravel040 from the existing game atlas, packed like the forest lab
   (AH colour/height; NR DirectX normal/roughness); reused the existing 2K Poly Haven `dry_ground_01` as a dry caliche proxy.
   No download, install or external call. See the CC0 list below and `docs/RESOURCES.md`.
1. `crop_refine.c`: real frozen-desc sim crops, Catmull-Rom bicubic to 1 m; 525,312 inertial droplets per crop, resistant cap 0.3x,
   soft layer 1.5x, 18 simultaneous thermal passes at 34 degrees; final clamp against the exact `Sim::tri` formula from
   `godot/extension/visual_terrain.cpp`. Water/river vicinity 0.06 m, gradient <=0.9 walkable 0.4 m, steep interpolation 0.4–10 m
   over gradients 0.9–1.8. Float results are nudged toward the sim if rounding would exceed the C budget.
   Exports height/control/colour/flow, thermal+wash+runoff rules, sim reference and strata phase maps.
2. `bl_strata.gdshaderinc`: portable material functions, no Terrain3D identifiers. Cap function ported from `rock.gdshaderinc`:
   period 47 m, dip +0.025x−0.018z, 10 m wobble, elevation ramp 342–375 m; cosmetic bedding period 7.3 m, varying thickness,
   cream/ochre/red/grey-purple colours and roughness. Terrain3D override retains the add-on's MIT vertex/clipmap path.
3. Triplanar rock above 40 degrees; thermal/apron talus; discharge-driven sand/gravel wash; flat dry-soil proxy; vertically stretched,
   broken dark varnish, weighted by upstream flow within 12 m; pale band under the resistant cap; lichen on high flat mesa tops.
   Smooth offset-cell detiling plus 53 m macro tint. GPU appearance remains unobserved.
4. Forest-lab MultiMesh/chunk model (64 m, coordinate-seeded, queued around camera): 0.5–4 m fallen blocks on aprons,
   wash boulders, small pebbles, sparse dry seed shrubs/tussocks and dead snags; mesa uses tundra tussocks.
   Props sink into ground and darken at the base. Distance fades: pebbles 25–35 m, plants 90–120 m, blocks 180–230 m.
5. Reuses Sky3D/FREnv, warm 16.8 h sun, dusty haze and higher indirect light. RTX preset keeps SDFGI/volumetric dust;
   `FR_TIER=light` removes both SDFGI and fog. F3 reuses the forest overlay. Forward+ lighting is not verified.
6. `bl_play.tscn`: presets 1–6, plus capture-only 7 (canyon shape from 150 m), forest-style WASD/mouse/Shift/F/Q/E/G/T/Esc controls.
   `bl_shoot.gd`, `bl_pop.gd`, `capture_biome.sh` and `biome_checks.py` prepare the required still/tiling/dolly/cost checks.
   A coarse 16 m mesh from a real 4 km Star crop supplies the horizon outside the detailed square; its border uses detailed heights.
   It replaces invented far mountains, adds no sim detail, and still needs seam inspection in GL.

## Necessary coordinate correction

The brief's feature positions are **design coordinates**, not world metres: `tools/island/from_layout.mjs` preserves the 1.56 scale,
`core/src/terrain_layouts.inc:shape_height` divides world coordinates by it, and `cp_island_meta_json` multiplies the marks/regions by it.
The literal unscaled crop put the mesa centre at ~112 m and missed the plateau. The corrected crop contains the ~490 m plateau.

Requested centres in world metres: canyon (−873.6, 1092), mesa (−1653.6, −873.6). The exporter snaps to the sim grid.
Each source crop is **1048 m with a two-cell interpolation halo**: an unpadded 1024 m request has only 197 samples, whose endpoints span
1020.83 m, so it cannot support a complete 1024 m / 1 m output. With the halo, every bicubic kernel and every output sample stays inside
the actual sim crop. The final 1025² maps cover 1024 m; Terrain3D imports the first 1024² samples like the forest lab.
The shader adds the recorded crop origin before computing world-space strata. The frozen descriptor is unchanged (CRC 4741cef1).

Split Spire is a **named mark**, not a spire mesh or sculpted peak in the heightfield. The lab adds two polygonal pillar proxies at
(−998.4, 1435.2), heights 37/30 m and base radii 6/4.7 m, to make preset 6 inspectable. These are starting art values, not an accepted
world feature or sim obstacle. The owner must judge/replace that proxy; its silhouette has not been rendered here.

## Shape and density numbers

`shape-metrics.json` independently recomputes every sim triangle reference, water class and per-sample budget from `source.crop`.
1,050,625 samples per crop, **2,101,250 total**. Maximum discrepancy between stored sim reference and independent interpolation:
0.0322 mm. Float differences in the independent budget calculation are <0.0000002 m; the C budget-ratio maximum is 1.0.

| Crop | Max water delta (m) | Max walkable delta (m) | Max steep delta (m) | Water / walkable / steep samples |
|---|---:|---:|---:|---|
| canyon | 0.059999466 | 0.399999619 | 4.088509 | 43823 / 685287 / 321515 |
| mesa | 0.059999999 | 0.399999976 | 9.863831 | 58040 / 385045 / 607540 |

Effective source texel density (not counting upscaling): Rock022 1024×0.4 = **409.6 px/m**; talus, sand and gravel 512×0.8 =
**409.6 px/m**; dry soil 2048×0.2 = **409.6 px/m**. The three 512-source tiles remain 1024 atlas extractions, but their repeat rate
compensates for the original loss of resolution. Mipmaps enabled. These are material densities, not a claim that every screen pixel at 5 m
receives a base-level texel. Original 2K files are still preferable for variety. Atlas has no roughness map: reused sets have conservative
constant roughness (NR alpha 224/255), with additional bedding/varnish roughness from the include.

## Presets and counts (headless, LOADED instances only)

`headless.json`: every preset inside the crop, all queues settled, zero validation failures; both eye presets <30 degree ground slope.
These counts include streamed instances beyond their shader fade distances. They are **not rendered object/draw-call counts**.
Context mesh: 62,001 vertices and 114,816 triangles per loaded crop; two extra landmark mesh instances in canyon.

| Preset | World X,Z (m) | Camera Y (m) | Blocks | Wash boulders | Pebbles | Shrubs | Tussocks | Snags | GL ms / calls / texture MB |
|---|---|---:|---:|---:|---:|---:|---:|---:|---|
| 1 | -730.0, 1120.0 | 23.077 | 2223 | 34 | 1509 | 357 | 398 | 24 | unmeasured |
| 2 | -730.0, 1120.0 | 52.277 | 2223 | 34 | 1509 | 357 | 398 | 24 | unmeasured |
| 3 | -884.0, 1080.0 | 110.262 | 2085 | 48 | 1572 | 357 | 370 | 18 | unmeasured |
| 4 | -1182.0, -873.0 | 159.803 | 454 | 46 | 730 | 0 | 245 | 8 | unmeasured |
| 5 | -1300.0, -650.0 | 627.440 | 706 | 53 | 971 | 0 | 320 | 12 | unmeasured |
| 6 | -810.0, 1400.0 | 33.503 | 1969 | 21 | 1291 | 313 | 320 | 21 | unmeasured |
| 7 | -730.0, 1120.0 | 172.277 | 2223 | 34 | 1509 | 357 | 398 | 24 | unmeasured |

Presets: 1 wash eye 0.8 m; 2 same channel 30 m; 3 rim looking down; 4 mesa foot eye 0.8 m; 5 aerial camera 150 m above the plateau
at the target, rather than 150 m over the much lower foot; 6 badlands/spire proxy; 7 canyon shape reference at 150 m.

## Checks and remaining work

| Check | Result |
|---|---|
| Exact shape budgets | PASS; full-map independent check, JSON above |
| No source extrapolation | PASS; every bicubic kernel inside padded source |
| >=400 effective px/m | PASS by source dimensions and UV scale, not a rendered judgement |
| Script/parser and shader construction | PASS; `--check-only` then all presets under headless Dummy renderer; no runtime/script/shader errors |
| Camera/scatter/context loading | PASS; 7/7, queues settle, context exists |
| C tool | PASS; `-Wall -Wextra -Werror`; AddressSanitizer + UBSan on canyon, no diagnostics; all seven output maps identical between sanitized O1 and release O2 |
| Shell/Python tools | Syntax checks pass; unchanged `tools/look` tiling function loads; absent capture fails with an explicit missing-baseline message |
| Six software GL stills + light tier | BLOCKED by local display socket denial |
| P0 aerial side-by-side of the same spots | BLOCKED; available P0 sheet contains different cameras. CPU sim/refined pairs are not P0 substitutes |
| Tiling <= forest round 2 | UNMEASURED; round 2 code/assets exist, round2 evidence README/stills are absent here and in the forest-real-2 worktree |
| Three 30-frame dolly bands, <0.06 luminance delta | UNMEASURED; capture paths/tool prepared |
| Software GL frame-time ratio <=1.10 | UNMEASURED; same-host forest capture prepared |
| RTX <=16.6 ms at 1080p in every preset | OWNER CHECK; F3 overlay |
| Owner visual verdict / tracker Passed | PENDING |

All four CPU diagnostic JPGs were opened. They preserve the plateau outline and channels, with finer rilling within the budget.
Those views corrected the initial misplaced cameras; the final wash camera slope is ~4.05 degrees and mesa foot ~20.57 degrees.
No texture colour, lighting, material tiling, prop silhouette, crop/context seam or popping judgement can be made from those maps.
In particular, the dead shrubs/snags and Split Spire are procedural proxies and must be inspected in the actual rendered view.

## CC0 sets to add/download later

These exact IDs already have licence provenance in the repository; remote availability was not checked offline. No guessed new asset IDs.

| Provider / ID | URL | Licence | Later addition |
|---|---|---|---|
| ambientCG Rock022 | https://ambientcg.com/a/Rock022 | CC0 1.0 | original 2K albedo/GL normal/height/**roughness** for sandstone bedding |
| ambientCG Ground108 | https://ambientcg.com/a/Ground108 | CC0 1.0 | original 2K talus, replacing 512 effective detail |
| ambientCG Ground079S | https://ambientcg.com/a/Ground079S | CC0 1.0 | original 2K wash sand |
| ambientCG Gravel040 | https://ambientcg.com/a/Gravel040 | CC0 1.0 | original 2K wash gravel |
| ambientCG Rock061 | https://ambientcg.com/a/Rock061 | CC0 1.0 | add a second warm cracked rock material after review |
| Poly Haven dry_ground_01 | https://polyhaven.com/a/dry_ground_01 | CC0 | already present at 2K; reuse until a true caliche/clay scan is selected online |

## Reproduce and finish the blocked checks

From the worktree root, without installing or downloading anything:

```sh
python3 tools/forest_real/pack_biome.py
tools/forest_real/make_crops.sh
python3 tools/forest_real/biome_checks.py shape godot/labs/forest_real/data/crops docs/evidence/biome-look/mesa-1/shape-metrics.json
```

On a host where Xvfb can bind sockets:

```sh
tools/forest_real/capture_biome.sh "$PWD/docs/evidence/biome-look/mesa-1"
```

The script uses `LIBGL_ALWAYS_SOFTWARE=1`, `timeout`, `nice -n 10`, `xvfb-run -a`, `--audio-driver Dummy`, `--rendering-driver opengl3`,
checks new scripts first, captures 1920×1080, records a same-machine forest r2 baseline, both tiers, unrefined shape views and 90 dolly JPGs.
No unrecorded process killing. Generated contacts are aids for inspection; OPEN every preset and every dolly frame/contact, fix what reads
wrong, recapture and rerun `biome_checks.py captures` before presenting a visual pass. Obtain same-position game/P0 aerial views separately.
Software ratios use matched eye/mid/aerial categories (biome presets 1/2/3/4/5/6 vs forest 1/8/3/7/4/3); world camera positions and content
necessarily differ, so report that limitation. All numeric targets remain the brief's starting targets, not owner acceptance.

## For the game (draft only)

Recipe: `godot/labs/forest_real/data/crops/biome_looks.json`. Portable include: `shaders/bl_strata.gdshaderinc`.
`bl_fragment.gdshaderinc` is the Terrain3D adapter and does **not** port directly; `bl_block.gdshader` is the lab prop example.

| Lab input / technique | Game replacement |
|---|---|
| Crop height / sim.r32 | authoritative terrain heights plus budgeted visual terrain; C sim remains unchanged |
| Thermal/apron mask (rules.R) | relief.B sediment / vmaps.B talus; extend visual-erosion cache as planned |
| Wash / discharge (rules.G) | vmaps.R flow, river/water maps; keep dry washes distinct from water |
| Upstream runoff (rules.A) | discharge sampled above a face/lip; visual hydrology output |
| Recomputed cap/bedding + strata.r32 | actual world position plus the same generator constants; phase texture optional for authoring |
| Dry top / cliff selection | slope, material id, biome/look weights; plateau tundra climate controls tussocks/lichen |
| Chunk-seeded props | visual scatter weights; authoritative obstacle records replace any sim-owned objects |
| Lab Split Spire proxy | accepted landmark art at the desc mark; owner decides shape/size, do not introduce a sim obstacle here |
| Sky3D / SDFGI settings | game's real sky and planned Forward+ engine-lit path (I1); no game renderer change in this branch |

## Handoff

Uncommitted as explicitly requested; no push/install/merge. Local main has 20 commits absent from this branch (branch has 16 of its own).
Claude/Sonnet must save the WIP, merge `claude/v0.1-restore`, resolve and rerun relevant checks before review. Nothing is tracker Passed.
The existing Terrain3D Linux binaries were copied locally from the forest-real-2 worktree into the ignored add-on bin directory; no add-on
source edit. A checkout lacking those ignored binaries still needs the existing lab add-on setup procedure.

Owner RTX command (run from this worktree):

```sh
godot --path godot/labs/forest_real --rendering-method forward_plus --resolution 1920x1080 res://bl_play.tscn
```

Press 1–6 and F3. `FR_TIER=light` selects the tier without SDFGI/fog. This command is for the owner; the agent did not run it.
