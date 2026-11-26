# World look plan: one realistic PBR world over the procedural island (Opus, 2026-11-26)

Plan only (A172). Builds on A161 (close is enough), A168 (PBR for every biome), A169/A171 (forest round 1 liked, water bad up close),
A157 (reference looks), A101 (Star massif frozen), A154 (exploration rules), and on what exists: the forest realism lab
(`lab/forest-real`, `godot/labs/forest_real/`), the biome gallery (`lab/biome-gallery`), the game terrain
(`godot/game/island/terrain_*.gd`, `godot/game/shaders/terrain_body.gdshaderinc`, `rock*.gdshaderinc`), visual erosion
(`godot/extension/visual_terrain.cpp`), climate M1 biomes (`core/include/cpore/climate.h`), M3 trunks, `docs/plans/island-realism.md`
parts IV, VI, X (impostors, ground materials, budget) and the water plan (`plan/water:docs/plans/water.md`). Nothing here repeats those
plans; it says how they meet. All numbers are starting values unless a source is given; each names the check that confirms it.

## 0. Summary
- **One look:** scanned CC0 PBR ground (Poly Haven, ambientCG), blended per pixel by height maps under rules of slope, height, moisture,
  strata and wind; dense instanced vegetation with three LODs and impostors; real sky, aerial haze and full lighting on the RTX tier.
- **The island keeps its shapes.** The C core owns the heights; looks only add what the eye sees under the budget the visual
  erosion already enforces (0.4 m on walkable ground, 0.06 m at water, 10 m on cliffs).
- **The game keeps its own terrain renderer** and takes the lab's techniques into it; Terrain3D stays a lab and authoring tool (§3.1).
- **Two blockers to integrate the lab look:** the game runs `gl_compatibility` (no SDFGI, volumetric fog, SSAO, SSIL, glow), and its
  terrain lights itself (`ambient_light_disabled`, `scene_out()` in `look.gdshaderinc`), so engine GI cannot reach it. Integration step I1
  adds a Forward+ high tier with an engine-lit shader path (Q1).
- **Loop:** one biome per round in a lab on a crop of the real island, owner judges on the RTX, then the recipe moves into the game.
  Next: forest round 2 (close-up + water), then I1 (forest + meadow into the game), then mesa/canyon.

## 1. Per-biome style
Every biome is a **recipe**: up to 4 ground layers + 1 rock layer, the rules that weight them, a scatter list and an atmosphere tweak.
Recipes are data (`godot/game/data/biome_looks.json`), so lab and game read the same file. Material names below are search terms
on Poly Haven / ambientCG; the round's step 0 confirms the exact asset id, CC0 licence and records it in `docs/RESOURCES.md`.
Rock layers already in the game (`godot/game/textures/CREDITS.md`: andesite Rock048, strata Rock022, basalt Rock050, tuff Rock061,
scree Gravel040, talus Ground108, volcanic soil Ground039, sand Ground079S) are reused wherever they fit.

| Biome (CP_BIOME / source) | Ground and rock | Blend rules | Vegetation and props | Signature detail | Light and air |
|---|---|---|---|---|---|
| **Forest** (jungle = cloud forest, dry forest) | forest_leaves_04 litter, mud_forest, rocky_terrain_02 moss, rock_wall_02 (lab set) + a twig/needle litter layer | moisture (veg.A) → moss and mud; slope > 35° → rock; height blend; litter thickest under canopy (veg.R) | M3 trunks (sim obstacles) with bark PBR; ferns, shrubs (Poly Haven fern_02, shrub_03/04); logs, stumps, mossy rocks, fungi | moss on the up-facing side of rocks and logs (normal.y mask); dappled light; per-tree hue jitter with red/brown specks from the air (A157 look 2) | low volumetric fog in hollows at dawn; god rays through gaps; SDFGI for bounce under canopy |
| **Meadow** | leafy_grass, dry grass/soil, pebbles in drainage lines | grass where veg.B high; soil on convex (exposure); pebbles where flow (vmaps R) | 3 grass species in clumps, flower drifts by noise (fireweed, daisies, buttercups: lab values), lone firs, forest wall at the edge | wind waves through grass (colour + bend), seed heads catching backlight | open, high sun, light haze; cloud shadows later |
| **Mesa / canyon** (badlands + plateau, canyon channel) | red/ochre sandstone (layered), Rock022 strata, caliche/dry clay, talus Ground108, sand Ground079S | strata bands on faces (generator cap rock, period 47 m); talus on aprons (vmaps B); sand in washes (flow); desert varnish on vertical faces below cap rock | sparse shrubs, dry grass tufts, dead snags, fallen blocks at cliff feet, rounded boulders in washes | **strata bands + talus cones + varnish streaks + undercut cap rock edge** | warm low sun, long shadows, dusty yellow haze, bright bounce light on canyon walls |
| **Ridges / mountains** (alpine, cliff) | Rock048 andesite, Gravel040 scree, alpine turf, lichen-spotted rock | slope → rock; exposure (convex) → bare rock; scree on aprons; turf in concave; tundra colours above treeline | cushion plants, low shrubs in gullies, boulder fields, krummholz firs at treeline | sharp ridgelines (exposure), scree fans with sorted size, lichen patches | thinner haze high up, blue aerial perspective on far ridges (A157), rim light at dusk |
| **Snow / tundra** | snow (two: fresh and wind-crusted), Rock048, tundra moss/grass | snow by M2 temperature + slope < 40°; wind-scoured convex faces show rock; drifts in lee hollows | lichens, low tussocks, bare rocks poking through | sastrugi (wind ripples on snow, shader), blue in shadow, sparkle at grazing sun | cold white-blue light, high exposure care (AgX) |
| **Desert dunes** (desert; dunes on the next island, A106) | fine sand (two tones), Ground079S, gravel pan (reg), caliche | wind ripples on sand oriented by the trade wind (climate wind_x/y); darker interdune flats; slip faces lighter | rare shrubs, bleached bones/rocks, worm-dune landmark later | **ripples perpendicular to wind, sharp crest line, slip-face streaks** (shader on top of the heights the dune lab will make) | heat shimmer near ground (Forward+ only), pale dusty sky |
| **Volcano** (volcanic material, volcano site mark) | Rock050 basalt, Ground039 volcanic soil, ash, pumice/cinder | flows by material; ash on gentle slopes; fresh flows near the vent darker and rougher | almost bare; first ferns and grasses in cracks on old flows | **cooling lava cracks: emissive veins (temperature texture) + steam vents (GPU particles)**; sulphur-yellow rims | haze tinted by plume; night glow lights the plume from below |
| **Coast / beach / atoll** (beach, reef, sea) | coast sand (white for reef coasts, grey for volcanic), wet sand, coast rocks, shell/coral rubble | wet band by distance to waterline (darker, glossy); dry sand above; rocks on steep coast | palms or coastal shrubs, driftwood, kelp wrack line | turquoise shallows → deep blue with a white sand strip (A157); foam line; wet sheen | bright, salt haze, sun glint |
| **Underwater** (reef, trench) | coral sand, reef rock, silt in deep parts | depth bands; ripples on shallow sand | kelp, corals, sea grass (underwater lab, STATUS) | caustics on the bed, light shafts, depth-coloured fog (Noniv/abyssal-garden technique, MIT) | absorption by depth (red gone at ~5 m) |
| **Swamp** (visual only: flat + wet, Q5) | mud, wet moss, peat, standing water | veg.A wetness > 0.8 on slope < 3°; puddles where flow pools | reeds, sedges, dead trees, lily pads, hummocks | water between tussocks, rotten logs, mist | low fog, greenish cast, flies (motes) at dusk |

**Good at eye level** comes from: texel density (≥ 400 px/m within 5 m, §4), no visible tiling (hex-tiling + dual scale), height-blended
transitions (pebbles sit between grass blades, not a fade), ground clutter in every view, grounding (dark contact at every stem and rock base),
backlit thin things (leaves, grass, petals). **Good from the air** comes from: macro colour variation (Terrain3D-style macro variation from
our relief and climate maps), per-instance hue jitter, canopy as one mass with gaps, impostors that match the mesh colour (ΔE < 3, island-realism
T0), and aerial haze that separates ridges. Each round checks both (camera presets eye 0.8 m, 30 m, aerial 150 m).

## 2. Forest close-up and water (round 2)
What makes a forest read as real at 0.8 m (the creature's eye; round 1 gaps in the lab README):
1. **Grass with variety**: three species, thinner blades (half today's width), some cards with alpha texture for fine grass, seed heads,
   dry and broken blades (10-15 %), colour noise at two scales. Clumps, not a uniform carpet.
2. **Ground clutter at three scales**: litter layer in the ground texture (leaves, needles, twigs); small meshes (twigs, pinecones, fungi,
   pebbles; 1-5 per m², 0-25 m); big props (fallen logs, stumps, half-buried mossy rocks; one every 100-300 m²). Rocks sink 20-40 % into the ground.
3. **Leaf and grass translucency**: backlight term (Godot `BACKLIGHT`) on leaves, ferns, grass, petals; sun behind the canopy must glow green-yellow.
4. **Bark**: scanned bark PBR, triplanar on the procedural trunks, root flare, moss on the wet side.
5. **Height-blended terrain**: layer height maps decide the edge (moss fills cracks of rock, mud between pebbles); blend sharpness tuned.
6. **Grounding**: Godot 4.7 has no contact shadows, so fake them: darken the base of every instance (vertex AO), darken grass blades near the
   root, an AO term under logs and rocks (decal on Forward+, baked into the ground colour map in the lab), tight first shadow cascade (0-20 m), SSAO radius small.
7. **Decals** (Forward+): moss and dirt on rocks, leaf drifts against logs, wet patches near water.
8. **Water (A171)**: depth from the heightfield (works in both renderers, no depth texture needed), Beer-Lambert absorption, refraction of the
   bed, flow map along the stream, foam at banks, rocks and drops, SSR with Fresnel, wet dark banks, ripples by speed, caustics on the shallow
   bed; plus a pond. Details and numbers in `docs/briefs/forest-real-2.md`. The hydrology (where water is) stays in the water plan; this is
   only the look, written as a shader include the game's `water.gdshader` and `river.gdshader` will reuse.

## 3. Integration without losing the procedural world

### 3.1 Terrain3D or our own renderer: our own, with the lab's techniques
Honest comparison for the game (the lab keeps Terrain3D):
| | Terrain3D in the game | Our terrain renderer extended |
|---|---|---|
| Heights | a second copy imported each load; its clipmap surface is not `TerrainData.ground()` (the exact LOD0 surface feet, camera, grass and the sim agree on), so feet float or sink | one source: sim heights + visual erosion, already exact |
| Size | regions of 1024 at chosen spacing; a 5 km island at 1 m = 25 regions, ~100 MB heights + control | geomipmap with geomorph, 7 LODs to 3.8 km, already no-pop |
| Materials | control map 2 textures per vertex, height blend, detiling, dual scale, macro variation, triplanar projection: the reason the lab looks good | per-pixel weights from biome/slope/strata, hex-tiling planned (G1), triplanar rock and strata exist; lacks height blend, macro variation, dual scale, roughness |
| Renderers | Forward+/Mobile first; Compatibility support not verified by us | built for Compatibility; needs an engine-lit Forward+ path |
| Risk | GDExtension binary per platform, version pinning, WASM/web build unclear | ours to maintain |
Verdict: **extend our renderer** (port the five Terrain3D material features into `terrain_body.gdshaderinc` as a `ground_pbr.gdshaderinc`),
keep Terrain3D for labs and for authoring the hand-made continent (A163), whose export goes into the C core anyway. The one thing we lose is
Terrain3D's 1 m vertices: Star massif's visual grid is 2.6 m (factor 2 at n 1536), so sub-2.6 m relief comes from normals, height-blended textures
and props (rocks, logs), not geometry. If the canyon floor or riverbanks look soft, a later step raises the visual factor locally (visual only).

### 3.2 Renderer tiers (Q1)
- **High (RTX 5060 laptop, 1080p, 60 fps, 16.6 ms)**: Forward+, SDFGI, volumetric fog, SSAO, SSIL, glow, AgX, SSR on water, decals, 2K
  texture arrays. Game shaders get `#ifdef`-free dual output: albedo/normal/roughness to the engine on Forward+, `scene_out()` on Compatibility
  (the pattern `forest_layers` already uses, `FL_OUT`). The real sky (H1/H2) stays ours; Sky3D settings (haze 0.00055) are only a reference.
- **Light (integrated GPU, 720p, 30 fps)**: Compatibility, today's custom light, sun visibility from `relief.A` as AO, 1K arrays, grass to 90 m,
  impostors from 50 m, no decals, water absorption without refraction.
- Budget (starting estimates, to measure on the RTX in I1): island-realism §10 table + SDFGI 2.5 ms, volumetric fog 1.0, SSAO 0.5, SSIL 1.0,
  SSR 0.5 = ~17.6 ms, over 16.6. Remedies in order: SSIL off, SDFGI half resolution, FSR 2 at 0.77 scale. The first RTX measurement decides.

### 3.3 Biome masks drive materials and scatter
- The biome id map (`biome_tex`, nearest, 5.2 m cells) is hard-edged. At load, bake **look weights**: 8 look groups (forest, meadow, scrub,
  arid rock, sand, alpine, snow, beach) into two RGBA8 textures at 768², blurred 15 m, warped by noise in the shader so borders are ragged.
  Swamp and volcano are not biomes: swamp from `veg.A` wetness + flat, volcano from `material == VOLCANIC` and `volcano` (Q5).
- Per pixel: pick the 2 strongest groups, each gives 2 ground layers + rock by its rules; height-blend; then rock by slope/strata. At most
  5 layers x 3 hex taps x 2 maps per pixel on high, 3 layers x 1 tap on light.
- Scatter reads the same weights: big trees from the C trunk records (M3, sim obstacles, unchanged); small flora, grass and clutter from a
  GDScript stream of 64 m chunks around the camera on worker threads (the lab's `fr_veg.gd` model), seeded by chunk coordinates so it is
  stable; density = recipe density x look weight x veg channel. No second placement of anything the sim knows.

### 3.4 Erosion detail: visual first, core later
- Star massif is frozen (A101) and its desc has `droplets: 0`: core erosion would move routes, nests and goldens. The visual erosion pass
  (`visual_terrain.cpp`) already adds rills, ridgelets and talus within the budgets, deterministically. **Extend it** (Q4): more droplets
  (0.12 → 0.5 per visual cell; the lab uses 2 per 1 m cell), a discharge map (SimpleHydrology, as the lab) feeding moisture and gully
  colour, strata-aware erodibility (cap rock resists, so mesa edges undercut), and a cache so the cost is paid once. Shapes stay; the sim never sees it.
- Core erosion (A169: any planet) stays a separate critical-C task for generated islands and the continent tool, after the water plan's
  terrain v6, so the two terrain-version bumps do not collide.

### 3.5 LOD and impostors for a 5 km island
Keep island-realism §6.4 (own octahedral impostors baked in Blender, 8x8 frames, alpha-scissor, ΔE < 3 at switch) with the lab's distances
on high (hi mesh to 170 m, mid to 420 m, impostor beyond 330 m with dithered cross-fade) and §6.4's light-tier distances. Beyond 2.5 km
the canopy is the terrain's own canopy tint + bump (the lab's `fr_farland.gdshader` idea). Grass: blades to 55 m, clumps to 150 m on high
(lab), 30/90 m on light. Draw calls ≤ 1,500 high / 600 light; impostor chunks 512 m.

## 4. Iteration loop
- **Each round = one biome**: brief → lab on a crop of the real island (`terrain_cli crop --crop X,Z,SIZE`, sim grid, then the lab's
  refinement keeps |lab height − sim surface| inside the visual-erosion budgets) → stills → owner on the RTX beside the reference → recipe and
  shader include go into the game in the next integration step. Shaders are written as plain `.gdshaderinc` files with no Terrain3D names, so they port unchanged.
- **Agents see layout only**: Mesa lavapipe is not installed (`/usr/share/vulkan/icd.d` has nvidia and radeon only; the SDK copy crashes,
  RESOURCES F7). Agents capture Compatibility stills (software GL) for layout, counts, tiling and popping; the owner's RTX run is the look
  verdict. When `vulkan-swrast` is installed, agents add Forward+ stills.
- **Order**: forest round 2 (close-up + water) → **I1** integrate forest + meadow into the game (Forward+ tier, ground_pbr include, look
  weights, streamed scatter; nest valley and forest vale) → mesa/canyon (Star massif has both) → coast/beach/reef (delta, islet, reef;
  joins the water fix) → mountains/snow (the massif, 640 m) → volcano (volcano site) → underwater (queued lab) → swamp → dunes (next
  island, dune lab). This moves the A168 order (atoll, desert, volcano, snow) to what Star massif can show now (Q3).
- **Checks every round** (numbers are starting values):
  | Check | Target | How |
  |---|---|---|
  | Frame time, RTX high, 1080p | ≤ 16.6 ms in every preset; biome share ≤ its §3.2 line | owner reads the lab's ms overlay (key F3, added in forest round 2) |
  | Frame-time ratio, software GL | ≤ 1.10 vs the previous round | agent, same presets |
  | Texel density at 0.8 m | ≥ 400 px/m within 5 m (1080p, Godot's 75° vertical fov: one pixel ≈ 2.8 mm at 2 m, i.e. 360 px/m to match the screen) | computed from uv scales, printed by the lab |
  | No tiling at 0.8 m and 30 m | `score.py tiling` ≤ target (LOOK) on presets eye/mid | agent |
  | No popping band | max per-frame luminance change in a 30-frame dolly through every LOD switch < 0.06 (island-realism T0) | agent |
  | Shape kept | max |lab − sim surface| ≤ budget; P0 review sheet still reads as Star massif | agent |
  | Counts | draw calls, instances, texture MB per preset logged | agent |

## 5. Briefs and questions
- `docs/briefs/forest-real-2.md`: forest close-up + water, ready to launch (lab/forest-real).
- `docs/briefs/biome-look-1.md`: mesa/canyon on crops of Star massif.
- I1 (integration) gets its own Opus brief after forest round 2 is judged.

Owner questions (default in bold):
1. Game renderer: **add a Forward+ high tier for the RTX, Compatibility stays the light tier**, or stay Compatibility only (the lab look would not carry over).
2. Terrain3D: **labs and continent authoring only; the game extends its own terrain with the lab's techniques**, or adopt Terrain3D in the game.
3. Biome order: **forest r2 → I1 → mesa/canyon → coast → mountains/snow → volcano → underwater → swamp → dunes (next island)**, or A168's order.
4. Stronger visual erosion on Star massif (visual only, same budgets, sim and routes unchanged): **yes**.
5. Swamp as a visual look from wetness (no new sim biome) and volcano from material: **yes**.
