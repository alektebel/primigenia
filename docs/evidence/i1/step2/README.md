# I1-2 evidence: ground PBR, look weights, wet banks, caustics, far canopy (AL-4)

Software GL (llvmpipe), Compatibility with `CPORE_LIT=1` (the engine-lit path), 320x180, grass hidden (`off=grass`) so the ground shows. **Layout and
materials only: Forward+ (SDFGI, SSAO, volumetric fog, AgX) was not seen.** The owner's RTX run is the verdict.

## Stills
- `i1base-eye-grass.jpg`, `i1base-eye-pond.jpg`: I1-1 albedos (`off=ground_pbr`), flat saturated green.
- `pbr3-eye-grass.jpg`, `pbr3-eye-pond.jpg`: ground PBR on, after the fixes below (height blend by weight, per-layer tint).
- `pbr-eye-forest.jpg`: forest edge on the ring slope (the wall is steep, so it keeps the photo rock; forest ground shows only below about 35 degrees).
- `pbr-aerial-150.jpg`: 150 m over the valley, taken before the tint fix (pale ground). Far canopy only starts at 600 m: not covered by a still.
- `pbr-eye-grass.jpg` (first version) read khaki and grey: the height blend let low-weight layers with bright height maps win, and the photo grass layer is khaki
  (mean 151, 132, 89). Fixed: effective strength = weight x height, and `GP_TINT` greens the grass layer (the lab used a colour map the game does not have).
- `look-map-greybox.jpg`, `look-map-star.jpg`: the baked look maps (R forest, G meadow, B bank).

## Numbers
- Heights and hashes: `facts-before.txt` vs `facts-after.txt`: terrain hash, vhash and the ground()/visual_ground() sample hash identical for greybox and Star, seeds 1/7/42.
  `git diff claude/v0.1-restore -- core godot/extension` is empty.
- Suites: `make godot-test` 2757 checks, 0 failures (before merging main; test_look_map adds 21); first-loop e2e seeds 1/7/42 20 checks 0 failures each
  (hashes 26992858144f7c32, e631d54a25b5be19, 127b977be25747c7); godot-play-test 247/0; godot-devtools-test 1876/0 (after the merge of main).
- Texel density within 5 m (2048 px per repeat x uv scale): grass/forest_floor/rock/moss/litter/dry_soil 410, mud 450, pebbles 512 px/m (>= 400).
- Tiling at the eye (0.8 m, 1280x720, flat plane with the recipes, `tools/look/ground_probe_score.py`): meadow 0.045 (lab nest 0.079, valley-grass 0.176), forest 0.048, bank 0.086
  (lab pond bank 0.084: 2 % over, inside the metric's noise). Not measured on the full terrain: software GL needs minutes per frame.
- Popping (`i1_ground_probe.gd mode=pop`, 30 frames across the 30 m and 40 m bands): max per-frame luminance change 0.0007 (0.0010 in the far half), gate 0.06.
- Light tier: no light-path file changed except gated code. Stills of the new and the I1-1 build differ by mean 5.6-5.9 per channel, but two runs of the I1-1 build differ by 5.2-6.1
  (clouds), so it is the noise floor; not a pixel-exact diff.
- Software-GL cost of the PBR path: 35-104 s per frame with it on, 8.6-15.5 s with `off=ground_pbr` (same machine, loaded): 4-7x, far over the 1.15 target. The target
  cannot be met on llvmpipe (about 30 texture fetches per pixel); the real number is the RTX ablation row `ground_pbr` (budget 1.5 ms). Cost levers in order: detile 3 -> 1 tap
  (`gp_detile_dist`), layers 5 -> 3 (`GP_MAX_LAYERS`), normals off beyond 40 m, dual scale off.
- VRAM: two Texture2DArray at 44.7 MB each (BC7, 2K, mipmaps): about 90 MB; the light tier never loads them.

## Owner try (RTX)
1. `make godot`, then play the valley: eye 0.8 m on the home meadow (green, no visible tiling, texture under the grass), at the forest edge on the ring slope, at the pond bank
   (dark wet mud and pebbles, caustics on the shallow bed in sun); then fly the camera to about 150 m, and out to 600 m+ (crown-blob canopy tint over the forest).
2. `__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only make bench BENCH_TIER=high BENCH_ABLATE=1`: the `ground_pbr` row (budget 1.5 ms).
3. Say what reads wrong: tiling, colour (the grass tint 0.62/1.0/0.5 is a guess), banks, caustics, far canopy.
Known: the far canopy is simple (crown-sized value-noise blobs in natural colours, hue jitter, clearings) and stands in for the natural-painted tree crowns (A189, style C) until painted-1.
Steps 4, 5 and 6 of the brief are in one commit (WIP: i1-2 steps 4-6) instead of three.
