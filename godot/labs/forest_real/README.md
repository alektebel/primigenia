# Forest real lab (A168, A169)

Standalone Godot 4.7 project (no C extension, no autoloads): a 1 x 1 km eroded terrain with a meadow clearing and a stream valley, Terrain3D
with six CC0 Poly Haven PBR sets, Sky3D sky + Forward+ lighting (SDFGI, volumetric fog, SSAO, SSIL, glow, AgX), streamed grass, flower drifts,
shrubs/ferns and a tree forest with three cross-faded LODs. It does not touch the game; it is the look target for the realistic-PBR round.
`godot/labs/forest_layers/` (the previous lab) is untouched.

## Run it on the RTX (owner)
    godot --path godot/labs/forest_real --rendering-method forward_plus
or open the folder in the editor and press F5 (main scene `fl_play.tscn`). First open: let the editor import the textures (BC7 compression of 12 x 2K maps
takes a few minutes once; `.godot/` is not committed). Lighter tier: `FR_TIER=light godot ...` (no SDFGI / volumetric fog / SSIL). Terrain only: `FR_VEG=0`.

Controls: WASD + mouse, Shift fast, F walk/fly, Q/E down/up (fly), 1 meadow eye 0.8 m, 2 meadow 3 m, 3 forest edge, 4 aerial 150 m,
5 stream bank eye 0.8 m, 6 pond shore eye 0.8 m, 7 forest floor eye 0.8 m, 8 stream from 30 m, G toggle vegetation,
T cycle time of day (+2 h), **F3 frame-time overlay** (frame ms, CPU/GPU render ms, draw calls, objects, primitives, texture/video MB, loaded instances), Esc free the mouse.
Round 2 (A171/A172, brief WL-F2): water, grass species, clutter, bark, grounding. Details in `docs/evidence/forest-real/round2/README.md`.

## Stills
    godot/labs/forest_real/run.sh <out dir> [preset ids] [f=frames]       # software GL, Compatibility renderer: layout only, RES=1280x720
    RTX tier: godot --path godot/labs/forest_real --rendering-method forward_plus --script res://fr_shoot.gd -- /tmp/out 1 2 3 4   (needs a window)

## What is where
| File | Role |
|---|---|
| `tools/forest_real/terrain_gen.c`, `make_terrain.sh` | (round 2: also the pond, three cascade drops, wet banks, water maps `water_level.r32`, `water_flow.rgb8`, litter / dry-soil control layers) heightfield: ridged fbm + warped meadow ellipse + stream valley, then 2 M particle-erosion droplets (Beyer 2015 / SimpleHydrology discharge map); also writes the Terrain3D control map (slope, height, moisture, stream rules), macro colour, moisture, stream path. Output in `data/terrain/*.gz`, regenerate with `tools/forest_real/make_terrain.sh [seed] [droplets]` |
| `fr_data.gd` | loads the data, samplers (height, slope, moisture, meadow weight) |
| `fr_terrain.gd` | Terrain3D setup (8 ground layers incl. litter and dry soil), far ring with canopy relief (beyond the 1 km) |
| `fr_water.gd`, `shaders/fr_water.gdshader` + `fr_water.gdshaderinc` + `fr_ground_detail.gdshaderinc` | bank-to-bank water mesh from the water map (stream + pond), depth colour, refraction, flow, foam, Fresnel + screen-space reflection, caustics, wet-band helpers. The two includes have no Terrain3D names: the game can include them unchanged |
| `fr_overlay.gd` | F3 stats overlay (also used by `fr_shoot.gd` to print per-preset numbers) |
| `shaders/fr_prop.gdshader` | logs, stumps, mossy rocks, twigs, pebbles, cones, fungi: moss on up-facing normals, contact darkening |
| `fr_env.gd` | Sky3D + Environment (starting values, see below) |
| `fr_veg.gd`, `fr_meshes.gd`, `shaders/fr_*.gdshader` | scatter rules, streamed MultiMesh chunks, procedural meshes, wind / LOD-dither shaders |
| `fl_play.gd`, `fl_play.tscn`, `fr_shoot.gd`, `run.sh` | player scene, stills |
| `tools/bake_models.gd` | decimates the Poly Haven glTF into repo-sized `.res` meshes (`tools/forest_real/fetch_models.py` fetches them) |
| `addons/` | Terrain3D (Linux x86_64 libs only; the other platforms and the editor brush images are left out: re-fetch from the release for them), Sky3D |

## Starting values to verify on the RTX (A168 says each round is judged there)
- Volumetric fog density 0.0022 /m, length 160 m, sky_affect 0 (the first lab washed out at far higher density). Sky3D screen-space haze 0.00055.
- SDFGI 4 cascades, min cell 0.5 m. SSAO radius 1.6, SSIL radius 4, glow intensity 0.3, AgX, exposure 1.0.
- Sun at 15.3 h, shadows 4 splits to 420 m.
- Grass: 13 tufts/m2 within 55 m (9 blades each), 2.6/m2 larger tufts 40-150 m. Flowers: fireweed 3.6/m2 in drifts, daisies 3.9/m2, buttercups 1.2/m2.
- Trees: about one per 27 m2 in the forest, hi LOD to 170 m, mid LOD 110-420 m, far cones beyond 330 m.

## Rendering truth
Agents have no working Vulkan driver here (the lavapipe copy inside the Android SDK emulator segfaults in `libvulkan_lvp.so` on device enumeration; SwiftShader there lacks the X surface
extension), so Forward+ effects (SDFGI, volumetric fog, SSAO/SSIL, glow, AgX, TAA) were NOT seen by the agent. Stills from `run.sh` use the Compatibility renderer with the same
scene: they show terrain, textures, vegetation, sky and haze but not those effects. Installing `vulkan-swrast` (Mesa lavapipe) would let agents capture Forward+ on the CPU.

## Honest gaps against the references (2026-11-26 round 1)
- Forward+ look unseen by the agent. Expect to retune on the RTX: exposure (AgX 0.85 now), volumetric fog density, SDFGI energy, SSAO strength, Sky3D haze, grass colour.
- Grass is plain blade geometry with a flat-shaded look: no per-blade texture, no flowering heads on the grass, no wind-driven colour shift; blades are broader than the reference's.
- Conifers and broadleaf crowns are procedural (alpha-scissor needles / leaf blobs), not scanned: they read as a clean game asset, close to the stylised reference firs, not photoreal. Poly Haven fir/pine saplings were tried and rejected (see docs/RESOURCES.md F5).
- Beyond the 1 km square the land is a hazy noise-mountain ring with a procedural canopy shader, not real trees; from 150 m the far field reads as a flat mat compared with the flyover reference.
- Round 2 replaced the ribbon with real water and added clutter (see the round-2 evidence README for what is still open). No beach or lake beyond the pond, no god-rays beyond what volumetric fog gives.
- Trees have no collision; walk mode follows the heightfield; there is no shadow from grass.

## Mesa/canyon lab (WL-B1)

Separate main scene, existing forest scene unchanged:

```sh
godot --path godot/labs/forest_real --rendering-method forward_plus --resolution 1920x1080 res://bl_play.tscn
```

Keys 1–6: canyon eye / 30 m / rim, mesa foot / aerial, badlands and a lab Split Spire proxy. F3 shows frame/cost stats.
`FR_TIER=light` removes SDFGI and fog. New files use the `bl_` prefix; frozen Star crops and recipe draft are under `data/crops/`.
Evidence, numeric checks, source/coordinate corrections, offline assets, capture runner and remaining visual work:
`docs/evidence/biome-look/mesa-1/README.md`. The sandbox prevented Xvfb display creation; no rendered look or performance pass is claimed.
