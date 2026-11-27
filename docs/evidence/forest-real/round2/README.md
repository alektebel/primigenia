# Forest realism round 2: close-up and water (brief WL-F2, A171, A172)

Branch `lab/forest-real-2`. **What these numbers are:** software GL, Compatibility renderer, 960x540 (`godot/labs/forest_real/run.sh`). They show layout,
counts, tiling and popping. They do NOT show SDFGI, volumetric fog, SSAO/SSIL, glow, AgX, decals or SSR: Mesa lavapipe is not installed
(`/usr/share/vulkan/icd.d` has only nvidia and radeon, which agents must not use). The look verdict and the 16.6 ms number are the owner's, on the RTX.
Stills: `before_presetN.jpg` (round-1 code, same positions and the same Compatibility-only ambient boost for the dark shade) and `after_presetN.jpg`.

## Run it on the RTX
    godot --path godot/labs/forest_real --rendering-method forward_plus
First open: let the editor import the new textures (litter, dry soil, 2 barks, 4 prop models), a few minutes once. Keys: 5 stream bank, 6 pond, 7 forest floor,
8 stream from 30 m, F3 frame-time overlay (frame ms, CPU/GPU render ms, draw calls, objects, primitives, texture/video MB). `FR_TIER=light` for the light tier,
`FR_SSR=0` to turn the water's reflection trace off (compare cost), `FR_VEG=0` terrain and water only.

## Counts and frame time, software GL (round 1 -> round 2)
Frame time is the mean of 8 frames after all streamed chunks loaded, on a machine that other agents and the owner also use: the ratio is noisy (+-0.1 between repeat runs).
| preset | round 1 ms | round 2 ms | ratio | draw calls | objects | primitives M | texture MB |
|---|---|---|---|---|---|---|---|
| 1 meadow eye 0.8 m | 4337 | 5050 | 1.16 | 3169 -> 3540 | 3377 -> 3769 | 38.5 -> 38.4 | 209 -> 339 |
| 2 meadow 3 m | 8142 | 9013 | 1.11 | 3323 -> 3811 | 3534 -> 4043 | 43.7 -> 44.1 | 209 -> 339 |
| 3 forest edge | 5949 | 8613 | 1.45 | 2156 -> 2606 | 2367 -> 2838 | 32.8 -> 38.3 | 209 -> 339 |
| 4 aerial 150 m | 3428 | 4215 | 1.23 | 1961 -> 1972 | 2172 -> 2204 | 11.7 -> 12.1 | 209 -> 339 |
| 5 stream bank eye 0.8 m | 7312 | 8664 | 1.18 | 2979 -> 3476 | 3187 -> 3705 | 36.1 -> 36.9 | 209 -> 339 |
| 6 pond eye 0.8 m | 4954 | 6714 | 1.36 | 2111 -> 2349 | 2322 -> 2581 | 26.3 -> 25.7 | 209 -> 339 |
| 7 forest floor eye 0.8 m | 5182 | 5477 | 1.06 | 2312 -> 2764 | 2523 -> 2996 | 22.9 -> 27.1 | 209 -> 339 |
| 8 stream from 30 m | 8120 | 10700 | 1.32 | 2363 -> 2679 | 2562 -> 2899 | 29.9 -> 29.1 | 209 -> 339 |

mean ratio 1.23

Ratio target <= 1.25: mean 1.23, but forest edge (1.45), pond (1.36) and stream from 30 m (1.32) are over it. The levers if the RTX also shows it: props `shadows` off in
`fr_veg.gd` (logs/rocks are the extra shadow casters in the forest), `clutter` radius 30 -> 20 m, `FR_SSR=0`. Texture memory grows 130 MB (2K bark x 2, litter, dry soil, prop textures).
Draw calls are 2000-3800, over the 1500 (high tier) of the plan: it is round 1's structure (3 LODs x 5 tree meshes x 256 chunks) plus 2 layers; the impostor step of I1 fixes it.

## Checks
- **Texel density** (printed by the lab, `FRTerrain.texel_density()`): every ground layer 2048 px per repeat, uv scale 0.2-0.25 -> 409-512 px/m (round 1: rock 184, moss 287, forest floor 328). Target >= 400 px/m on the ground within 5 m: met by the textures (2 K).
- **Tiling score** (`tools/forest_real/measure.py tiling`, same autocorrelation as `tools/look/score.py`, lower is better):
  | preset | round 1 | round 2 |
  |---|---|---|
  | 1 meadow eye | 0.115 | 0.079 |
  | 5 stream bank | 0.198 | 0.176 |
  | 7 forest floor | 0.096 | 0.084 |
  Not worse on any preset.
- **Popping** (`fr_pop.gd` dolly + `measure.py pop`, 480x270, 30 frames, centre luminance): grass fade (40-57 m) max per-frame change **0.0107** (mean 0.0033); tree hi -> mid dither band (130-170 m) max **0.0152** (mean 0.0030); target < 0.06, met. The mid -> far band was not run.
- **Water data**: pond (-10.8, 95.0), 30 x 18 m, 1.5 m deep, surface 8.54 m; 16,000 water triangles in 15 chunks; three 0.45 m cascade drops; rock foam from 109 boulders along the stream and round the pond.
  Same seed, deterministic generator (the round-1 data regenerates byte-identical with `cmp`): only 14,804 height cells (1.4 %) differ from round 1, all within about 12 m of the water band (max 4.2 m, the pond bowl); the island's shape is untouched.

## What changed per brief step
0. F3 overlay (`fr_overlay.gd`), presets 5-8, per-preset numbers printed by `fr_shoot.gd`.
1. Water from a map (`terrain_gen.c`): surface level in a band round the eroded bed and in the pond, flow direction and speed, bed 0.25 m deeper mid-channel; bank-to-bank mesh `fr_water.gd`.
2. `shaders/fr_water.gdshaderinc` (+ `fr_ground_detail.gdshaderinc`): depth from the maps, Beer-Lambert sigma (0.45, 0.07, 0.04) + 0.10 /m turbidity, refraction offset normal x min(depth, 0.5) (falls back when the offset lands on something in front of the water), two-phase flow, ripple strength by speed, foam (banks, rock ring mask, bed drops with a trail), Fresnel (F0 0.02) with a 28-step screen-space trace and sky fallback, caustics.
3. Wet banks baked in the generator (control + colour map): mud over pebbles in a band 0.6 m out and 0.15 m above the waterline, albedo x 0.6 (colour map), roughness - 0.35 (colour map alpha), noisy edge; `fr_wet()` in the include is the same rule for the game.
4. Grass: three species (fine alpha-blade cards, tussock at half width 0.026 m, seed-head grass in patches), 12 % dry (half of those broken short), two-scale colour noise, clumping noise, backlight 0.35, root darkening 0.4 -> 1 over the lower 30 %.
5. Clutter: litter (Poly Haven forest_leaves_02) and dry soil (dry_ground_01) ground layers; small meshes 0-25 m (pebbles 0.5-3.5 /m2, litter sticks, pinecones, fungi on moist ground, Poly Haven twig clusters); big props to 100 m (mossy rocks sunk 20-40 %, logs, stumps) with moss on up-facing normals.
6. Bark: Poly Haven pine_bark and bark_brown_02 on the procedural trunks (cylinder-mapped, one repeat per 1.6 m: equivalent to triplanar on a vertical trunk), root flare, moss on one side, trunk darkening at the base; red/brown specks 3 -> 5 % of broadleaf crowns.
7. Grounding: contact darkening (0.5 -> 1) on props, trunks, crowns and grass roots; first shadow cascade 0-20 m; SSAO radius 1.6 -> 0.8; Forward+ decals under logs, rocks, stumps (AO blob) and leaf drifts against logs (max 420, off on `FR_TIER=light`).
8. Far forest: crown relief (vertex + normal), stand-height variation, clearings, hue jitter at two scales in `fr_farland.gdshader`.

## Honest gaps
- Forward+ unseen: water reflection (own trace, written and checked in Compatibility only), decals, SSAO radius, shadow cascades, fog on the water, exposure. Expect to retune on the RTX.
- Caustics are drawn on the water layer (light on the bed seen through the water), not on the Terrain3D shader: Terrain3D's material was not patched. `fr_bed_caustics()` is ready for the game's own terrain.
- Wet banks are baked, so they follow the water level of the data, not a changing one. Water has no waves from wind, no splashes, no underwater view.
- Preset 7 stills are dark: Compatibility has no SDFGI; there is a Compatibility-only ambient boost (1.8) in `fr_env.gd` for stills. Real shade comes from the RTX tier.
- Far land beyond 1 km is better but still smooth from 150 m up (preset 4); real trees there need the impostors of I1.
- Draw calls 2000-3800 (see above); no GPU numbers (agents have none). Popping measured on two bands only (grass fade and tree hi->mid), the mid->far band was not run (each software-GL dolly takes about 30 minutes).
- Props are not placed on the C side, so they are not part of any save: scatter only, as the rest of the lab.

## For the game (plan 3.1)
| Technique | Include | Data it needs | Where the game gets it |
|---|---|---|---|
| Water surface look | `shaders/fr_water.gdshaderinc` (+ `fr_ground_detail.gdshaderinc`) | level texture (surface height), bed height texture, flow texture (dir xz, speed), rock foam mask, 2 tiling noise textures | `water.gdshader` / `river.gdshader` feed level and flow from the water plan's hydrology (terrain v6); bed from `TerrainData.ground()`; rock foam from placed rocks |
| Caustics on beds | `fr_bed_caustics()` | water depth, sun elevation | depth = level - ground in the terrain shader |
| Wet band | `fr_wet()`, `fr_wet_albedo()`, `fr_wet_roughness()` | height over the waterline, slope | same level map; or bake like `terrain_gen.c` |
| Contact darkening | `fr_contact()` | height over ground | per-instance ground height (INSTANCE_CUSTOM.a) or vertex height |
| Props with moss on up faces | `shaders/fr_prop.gdshader` | per-instance ground height | scatter chunks (`fr_veg.gd` model) |
