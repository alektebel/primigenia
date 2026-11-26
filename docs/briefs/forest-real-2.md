# Brief: forest realism round 2, close-up and water (A171, A172)

**Tracker test (new, proposed id WL-F2):** "Forest close-up and stream (RTX)". How: run the lab on the RTX, presets 1, 5, 6, 7 and walk the
stream. Pass if: at the 0.8 m eye the meadow and the forest floor read as real ground (varied grass, clutter, no tiling, things sit on the
ground), the stream and the pond look like water up close (depth colour, see-through bed, flow, foam, reflections, wet banks), and every
preset holds ≤ 16.6 ms at 1080p. Plan: `docs/plans/world-look.md` §2.

**Where:** branch `lab/forest-real-2` from `lab/forest-real` (85d11637), worktree `/home/diego/Desarrollo/cpore-wt/forest-real-2`.
Project `godot/labs/forest_real/` only (+ `tools/forest_real/`, `docs/RESOURCES.md`, `docs/evidence/forest-real/`). Lab code, not critical code:
Sonnet 5.5 or Codex. Do not touch `godot/game/`, `core/`, or the add-ons.

**Rule for every shader written here:** put the technique in a plain include under `shaders/` with no Terrain3D names
(`fr_water.gdshaderinc`, `fr_ground_detail.gdshaderinc`), so the game can include it unchanged later (plan §3.1).

## Steps (one commit each, numbers are starting values to check on the RTX)
0. **Measure first.** Add an overlay (key F3): frame ms (CPU/GPU from `RenderingServer`), draw calls, instances drawn, texture MB. Add presets
   5 "stream bank eye 0.8 m", 6 "pond eye 0.8 m", 7 "forest floor eye 0.8 m under canopy", 8 "stream from 30 m". Record round-1 numbers on software GL.
1. **Water body.** Replace the ribbon with a bank-to-bank surface mesh along `stream.txt` (width from the eroded bed, not a fixed strip) and add one
   pond (~30 x 18 m, irregular shore, 1.5 m deep, fed by the stream) in `terrain_gen.c` (lab tool; regenerate the data, keep the seed).
   Export a water map (surface height, bed height, flow direction xz, speed) as a texture for the shader.
2. **Water shader** (`fr_water.gdshaderinc`):
   - depth = surface − bed from the water map (no depth texture, works in both renderers);
   - Beer-Lambert absorption per channel, starting σ = (0.45, 0.07, 0.04) /m plus turbidity 0.1 /m (clear-water absorption is strongest in red: Pope & Fry 1997), scattering colour for the deep tint;
   - refraction: screen texture offset by the normal x min(depth, 0.5) (Forward+; on Compatibility check whether `hint_screen_texture` works, else absorption only);
   - flow: two-phase flow map along the stream direction (Vlachos 2010, "Water Flow in Portal 2"), ripple strength and frequency scaled by speed;
   - foam: where depth < 0.08 m (banks), around rocks (a distance mask from the rock instances baked with the data), and where the bed drops
     along the flow (bed slope > 0.15); foam texture CC0 or procedural, advected by the flow;
   - reflections: Schlick Fresnel with F0 0.02; SSR on Forward+ (Environment `ssr_enabled`), sky reflection fallback;
   - caustics on the bed where depth < 1.5 m: animated caustic pattern added to the terrain lighting through the ground detail include, fading with depth.
3. **Wet banks.** Terrain darkens (albedo x 0.6) and smooths (roughness − 0.35) in a band 0.6 m out from the waterline and 0.15 m above it,
   with noise on the edge; mud and pebbles layers dominate inside the band.
4. **Grass variety.** Three species: fine grass (alpha-textured cards, thin), broad tussock blades at half today's width, seed-head grass;
   10-15 % dry or broken blades; two-scale colour noise; clumping by noise so ground shows between clumps. Keep the counts within ±20 % of
   round 1 unless the RTX numbers allow more. Backlight (Godot `BACKLIGHT`) 0.35 on blades and petals.
5. **Ground clutter.** Add a twig/needle litter ground layer and one dry soil layer (Poly Haven or ambientCG, CC0, 2K, record in RESOURCES).
   Small meshes 0-25 m: twigs, pinecones, fungi, pebbles (1-5 per m², by rules: needles under conifers, fungi on logs and wet shade).
   Big props: fallen logs, stumps, half-buried mossy rocks, one per 100-300 m², sunk 20-40 %, moss on the up-facing side (normal.y mask).
   Candidates: Poly Haven models tagged log, stump, rock, boulder (check each is a usable decimated mesh, as F5 found for saplings).
6. **Trees up close.** Scanned bark PBR (Poly Haven bark set, CC0) triplanar on the procedural trunks, root flare, moss on one side;
   leaf backlight 0.4; per-tree hue jitter with red/brown specks visible from preset 4 (A157 look 2).
7. **Grounding.** Vertex AO at the base of every instance (dark 0.5 → 1 over the lowest 15 % of height); blades darker at the root;
   an AO patch under logs and rocks baked into the colour map; first shadow cascade 0-20 m; SSAO radius 0.8 (was 1.6), check against halos.
   Decals (Forward+) for leaf drifts against logs and wet patches; skip on the light tier.
8. **Far forest (round-1 gap).** Improve the far ring's canopy from preset 4: gaps, height variation, the hue jitter of step 6; distant
   land beyond 1 km must not read as a flat mat. Small step, stop if it grows.

## Checks (in `docs/evidence/forest-real/round2/README.md`, JPG stills)
- Software GL stills of presets 1-8 before/after (layout only; say so). Forward+ stills only if `vulkan-swrast` gets installed.
- Texel density printed by the lab: ≥ 400 px/m on the ground within 5 m of presets 1, 5, 7 (plan §4).
- `tools/look` tiling score on presets 1, 5, 7 not worse than round 1; no visible repeat at 0.8 m.
- Popping: 30-frame dolly through each LOD band, max per-frame luminance change in the band < 0.06.
- Frame-time ratio on software GL ≤ 1.25 vs round 1 (this round adds water and clutter); the RTX number is the owner's.
- Counts table (draw calls, instances, texture MB) per preset.
- A short "for the game" list: which include, which data each technique needs, and which game map provides it.

## Rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a … --rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`,
`--check-only` for new scripts. No GPU flags, no installs (CC0 asset downloads are allowed and recorded with source and licence), no pushes.
Kill only pids you recorded; never `pkill`/`killall`. Never commit `cpore-refs` files. Commit WIP before stopping. Owner judges on the RTX:
end with the exact command for him (`godot --path godot/labs/forest_real --rendering-method forward_plus`).
