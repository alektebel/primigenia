# I1: Forward+ high tier, the forest look in the game, the dressed alpha valley (Opus, 2026-11-27)

Plan only. Tracker: **AL-4** (look in the game) and **AL-5** (frame rate) of `docs/plans/alpha.md`. Pillar 5 ("a world that looks real, close is
enough ... 60 fps on the RTX"), and pillar 4 (sight lines over the valley stay readable). Builds on `plan/world-look:docs/plans/world-look.md`
§3 (I1), A173 (1) Forward+ high tier with an engine-lit terrain, A175 (forest round 2 "pretty good now sincerely"), A177 (grey box kept as
the playability map). Source of the look: `lab/forest-real-2` (b6965f9b), `godot/labs/forest_real/`, evidence
`docs/evidence/forest-real/round2/README.md`. Every number is a starting value unless a source is given, with the check that confirms it.

## 0. Summary
- **Two tiers.** *High* = Forward+ on the RTX, the engine lights the terrain (sun + sky ambient + SSAO, SDFGI and volumetric fog available,
  decals, the water's own SSR). *Light* = Compatibility, exactly today's self-lit path (`scene_out()`, rock tiers 1-3). The tier follows
  the renderer already chosen by `RenderChoice` (`godot/game/render_choice.gd:184`, A24); override `CPORE_RENDERER=compat|forward_plus`.
- **The lit path also renders in Compatibility**, so agents can check layout on software GL with `CPORE_LIT=1`. They never see SDFGI, fog, SSAO
  or SSR; the owner's RTX run is the verdict.
- **Sim heights never change.** No `VERTEX` edit outside the shared geomorph code; `visual_terrain.cpp` budgets (walk 0.4 m, water 0.06 m,
  cliff 10 m, `godot/extension/visual_terrain.cpp:96-98`, clamp at `:321-324`) untouched; `vhash` and the C world hash are asserted equal before/after.
- **The look comes from the lab as plain includes:** ground PBR layers (8 x 2K), height blend, detiling, dual scale, macro variation, wet banks
  (`fr_wet()`), bed caustics, 3 grass species, clutter, props, bark, contact darkening, decals, the water include, the far canopy.
- **The alpha valley is dressed by a look map** (`godot/game/data/looks/greybox.look.json`: meadow, forest, bank, clearing zones and
  keep-outs); the grey box stays one switch away (`valley/look = dressed | grey`, `--grey`, console `look grey`).
- **A frame budget per feature**, measured by an ablation run of the AL-5 bench (`make bench ... BENCH_ABLATE=1`), with levers in a fixed order.

## 1. What exists (file:line)
| Piece | Where | Note for I1 |
|---|---|---|
| Renderer pick | `godot/game/render_choice.gd:184` `decide()`, `:202` `maybe_relaunch()`; called at `godot/game/game.gd:46` | auto Forward+ on discrete GPUs; `--script` runs are `blocked()` (`:174`), so the bench stays on the project default (`project.godot:412` `gl_compatibility`) unless given `--rendering-method forward_plus` |
| HQ env/sun/viewport | `godot/creature/render_tier.gd:31` `apply_environment`, `:56` `apply_sun`, `:67` `apply_viewport` | SSAO/SSIL on, SDFGI/fog behind env flags; extend here |
| Environment | `godot/game/island/environment.gd:7` (ACES, colour ambient, no fog) | high tier gets its own block |
| Day/night | `godot/game/island/day_night.gd:110-116` (sun transform, energy `Look.CREATURE_SUN_ENERGY` 4.4, ambient, exposure) | the engine-lit terrain follows this light; high tier needs its own energy/exposure scale |
| Terrain shaders | `godot/game/shaders/terrain_high.gdshader:2`, `terrain_medium.gdshader:2` (`ambient_light_disabled, specular_disabled`, `#define WORLD_LIT`), `terrain_low.gdshader:2` (unshaded) | |
| Terrain body | `godot/game/shaders/terrain_body.gdshaderinc:27` `vertex()` (geomorph), `:150` `fragment()`, `:313` `ALBEDO = scene_out(...)`, `:318` grey box | split vertex out so the lit shader shares it byte for byte |
| Self light | `godot/game/shaders/world_light.gdshaderinc:12` `light()` (shadow tint only) | not included by the lit path |
| Look | `godot/game/shaders/look.gdshaderinc:64` `aerial()`, `:97` `godot_albedo()`, `:110` `scene_out()`, `:119` `display_out()` | `godot_albedo` undoes a Compatibility-only conversion: wrong under Forward+ |
| Tier select | `godot/game/island/terrain_chunks.gd:9` `TIER_SHADERS`, `:39` `resolve_tier`, `:147` `build`, `:164` grey-box uniform | |
| Variant trick | `godot/game/island/world_light.gd:17` rewrites shader code into an unshaded variant | same pattern for lit variants of grass/water/river |
| Grey box | `data/islands/greybox.island.json` (1600 m, n 512, marks); `game.gd:25` `"greybox/look": true`, `game.gd:136-138` kit key, `game.gd:380` `island_choice()`; `godot/game/island/valley_props.gd:8`; `island.gd:376-380` | visual grid 0.78 m (`terrain_data.gd:13` `visual_factor`) |
| Grass | `godot/game/island/grass.gd:10-11` (torus NEAR_R 44 / FAR_R 140), `:68` `build`; `godot/game/shaders/grass.gdshader:2` | one MultiMesh: keep the torus, add species as extra MultiMeshes |
| Flora | `godot/game/shaders/flora.gdshader:4` (UV2.x -1 = bark, unwrapped seam UVs), `godot/game/island/flora_mesh.gd:34` `rod`, `:158` `trunk` | bark goes in here |
| Water | `godot/game/shaders/water.gdshader:2`, `river.gdshader:2`, `godot/game/island/water.gd:88`, `rivers.gd:65` | |
| Bench | `dev/alpha-tools` (uncommitted): `godot/devtools/tools/alpha_bench.gd` spots nest, valley-grass, pass, ledge, befriend-nest, raider-nest; Makefile `bench` with `BENCH_GODOT_ARGS` | prints avg/p95/p99/draws; no GPU ms, no VRAM, no ablation |
| Lab includes | `godot/labs/forest_real/shaders/fr_water.gdshaderinc:82` `fr_water_surface`, `:59` `fr_ssr`, `:21` `fr_flow_normal`; `fr_ground_detail.gdshaderinc:6` `fr_caustics`, `:22` `fr_bed_caustics`, `:30` `fr_wet`, `:35-36` wet albedo/roughness, `:39` `fr_contact`; `fr_farland.gdshader:15` `crowns`; `fr_prop.gdshader`; `fr_env.gd:44` env values; `fr_veg.gd:394` `_make_layers` (`:409-465` layer table), `:475` `_gen_layer`, `:764` `_make_decal`, `:847` `_update_streams`; `fr_terrain.gd:6` TEX, `:46-52` Terrain3D features, `:67` knobs | assets `assets/pbr` 32 MB (10 x 2K ah/nr webp), `assets/models` 6.3 MB (RESOURCES F8-F9) |

## 2. Design

### 2.1 Tiers and the lit switch
- `RenderTier.lit()` = `is_hq()` unless `CPORE_LIT=0|1` overrides. High = Forward+ and lit; light = Compatibility and self-lit (today).
- Shader-side renderer test: Godot's built-in `CURRENT_RENDERER` / `RENDERER_COMPATIBILITY` defines (4.4+; brief 1 step 1 verifies on 4.7
  with a 3-line shader, fallback a global uniform `cpore_lit`). `godot_albedo()` becomes identity when not Compatibility, so the sky,
  water and hero materials stop drifting in Forward+.
- High-tier environment (`RenderTier.apply_environment`, values from `fr_env.gd:44-92`): sky ambient 0.85, SSAO radius 0.8, glow 0.3,
  exponential depth fog + `fog_aerial_perspective` replacing `aerial()` (fog colour from the `fog_color` global each frame), volumetric fog
  0.0022 /m length 160 m, SDFGI 4 cascades 0.5 m (on/off by budget, §4), SSIL off by default. Tonemapper AgX exposure 0.85 (Q2).
- High-tier light scale: `day_night.gd:113-116` multiplies by `HQ_SUN_ENERGY` / `HQ_EXPOSURE` (starting 1.0 / 0.85 like the lab) instead
  of the hero's 4.4 / 0.926 when lit; creatures change with it (owner checks them too).

### 2.2 Engine-lit terrain
- Split `terrain_body.gdshaderinc:27-41` (`vertex()` and its uniforms) into `terrain_vertex.gdshaderinc`; both the old body and the new
  `terrain_lit.gdshader` include it. The geomorph and skirts are identical, so heights, feet and the camera agree as today.
- `terrain_lit.gdshader`: default lit render mode, `specular_schlick_ggx`, no `WORLD_LIT`, writes `ALBEDO` (linear), `NORMAL` (gn + tilt),
  `ROUGHNESS`, `AO` (cavity `surface.b`), never `scene_out()`. Existing materials (meadow, rock/scree/volcanic via `rock_sample()`, sand,
  snow) first output albedo without their baked light ramps (brief 1); PBR layers replace meadow/forest ground in brief 2.
- `terrain_chunks.gd:147` picks `terrain_lit.gdshader` when `RenderTier.lit()`, else `TIER_SHADERS[tier-1]` as today.

### 2.3 Ground PBR (brief 2)
- 8 layers from the lab (`grass, forest_floor, rock, moss, mud, pebbles, litter, dry_soil`) in two `Texture2DArray`s (albedo+height,
  normal+roughness, the lab's packing), 2K on high. `game/textures/ground/`, CREDITS + RESOURCES (F8 ids).
- `ground_pbr.gdshaderinc`: per pixel the 2 strongest look groups x 2 layers each + rock, height-blended (sharpness 0.55), detiling
  (rotation 0.15 per hex cell, 3 taps near, 1 tap beyond 40 m), dual scale (x0.25 beyond 30 m), macro variation (0.86/0.9/0.8 to 1.1/1.05/0.95,
  `fr_terrain.gd:67-72`), uv scale 0.2-0.25 (409-512 px/m).
- **Look weights:** `look_tex` RGBA8 (R forest, G meadow, B bank/wet, A clearing), ~2 m texels, blurred 15 m, noise-warped in the shader.
  Star massif: baked from `biome_tex` + `veg_tex` (forest = jungle/dry forest + canopy veg.R; meadow = meadow/scrub). Grey box: baked from
  `greybox.look.json` (§2.6). Recipes in `godot/game/data/biome_looks.json` (world-look §1), forest + meadow only in I1.
- Wet banks: `fr_wet(height_over, slope, noise, 0.15, 0.6)` with `height_over = visual ground - level` from `level_tex`; caustics on beds
  under water with `fr_bed_caustics()`.
- Far canopy: beyond 600 m the lit terrain takes `fr_farland`'s crown tint + crown normal over forest weight, **albedo and normal only, no vertex
  displacement** (the lab displaced vertices; the game must not).

### 2.4 Scatter (brief 3)
- Grass: keep the torus (`grass.gd`), one MultiMesh per species (fine cards, tussock 0.026 m half width, seed-head in patches), 12 % dry,
  backlight 0.35, root darkening 0.4 -> 1 over the lowest 30 %; density x look weight (meadow 1.0, forest floor 0.25). 3-6 draw calls.
- `godot/game/island/ground_scatter.gd`: the lab's `fr_veg.gd` model (worker-thread generation, seeded by chunk coords, main thread applies at most
  one chunk per frame) for **clutter** (0-25 m, 24 m chunks, no shadows: pebbles 0.5-3.5 /m², sticks, cones, fungi on moist ground, twig clusters)
  and **props** (to 100 m, 64 m chunks, mossy rocks sunk 20-40 %, logs, stumps, one per 100-300 m²), shader `prop_ground.gdshader` from
  `fr_prop.gdshader` (moss on up faces, `fr_contact`). Decals (Forward+ only, max 420): AO blob under props, leaf drifts against logs.
- **Visual only, so placement respects play:** props ≤ 0.45 m tall on walkable ground (inside the 0.4 m walk-budget feel), taller only on slopes
  > 35°; keep-outs from the look map (nest, marks, channel centre lines, pass) and from `StageSetup.trunk_free` sites (`stage_setup.gd:102`).

### 2.5 Trees and water (brief 4)
- Bark: `flora.gdshader` samples `bark_pine` / `bark_broad` arrays where `UV2.x == -1` (seam UVs already unwrapped), 1 repeat per 1.6 m,
  moss on one side, base darkening; leaf backlight 0.4; red/brown crown specks 5 %.
- Forest stands in the valley: on the ring slopes and crest shelf and outside the keep-outs (Q4); LOD hi to 170 m, mid to 420 m, impostor
  beyond 330 m (world-look §3.5); draw calls ≤ 1,500 high.
- Water: copy `fr_water.gdshaderinc` + `fr_ground_detail.gdshaderinc` to `godot/game/shaders/` as `water_look.gdshaderinc` +
  `ground_detail.gdshaderinc`; split a core `fr_water_core(depth, dir, speed, ...)` out of `fr_water_surface` so the game passes depth from
  `ground_tri()` and flow from the river ribbon tangent (lakes: speed 0). High tier: `water.gdshader` / `river.gdshader` lit variants call it;
  light tier keeps today's water.

### 2.6 The alpha valley look map and the grey switch
- `godot/game/data/looks/greybox.look.json` (data, no C): zones in metres (circle, ring, polyline + width, feather), priority order:
  meadow floors (home hollow, grazer and raider hollows, channel floors), forest (valley cliff ring slopes ±30 m around r 210 m, crest shelf,
  channel walls), bank (pond at (0, 40) r 6 m + 3 m, sinkhole rim), clearing (half-see knoll line), keep-outs (nest r 15, every mark r 12,
  channel centre lines ±4 m, pass guard r 20). Positions from `data/islands/greybox.island.json` marks.
- Sight lines stay (pillar 4, A154): the FL1 framing check (both marker tops at 1280x720) and a new check that the far needle and both hollow
  markers stay unoccluded from the hatch camera.
- Switch: setting `valley/look` = `dressed` (default) | `grey`; old `greybox/look` key migrated once (true -> grey only if the player set
  it explicitly; the default becomes dressed); `--grey` on the command line; console `look grey|dressed` (live: terrain uniform +
  scatter/props visibility; full grey after the next island load). Kit key `game.gd:136-138` uses `valley/look`.

## 3. Measuring (AL-5 bench, extended in brief 1 once `dev/alpha-tools` is merged)
- `make bench BENCH_TIER=high|light BENCH_LOOK=dressed|grey BENCH_ABLATE=0|1` (Makefile adds `--rendering-method forward_plus` for high;
  `--resolution 2560x1440`, 10 s per spot + 2 s warmup).
- The bench adds GPU and CPU render ms per frame (`RenderingServer.viewport_set_measure_render_time` + `viewport_get_measured_render_time_gpu/cpu`),
  texture VRAM (`RENDERING_INFO_TEXTURE_MEM_USED`) and, with `BENCH_ABLATE=1`, re-runs each spot once per feature switched off
  (`off=` keys below): feature cost = avg GPU ms(all on) - avg GPU ms(feature off). About 6 spots x 12 s x 12 runs = 15 min on the RTX.
- Agents run it on software GL only as a smoke (`BENCH_SECONDS=0.5`) and for a light-tier ratio vs the previous commit (≤ 1.10).

## 4. Frame budget (RTX 5060 laptop, 2560x1440, high tier; GPU ms, starting values)
AL-5 asks avg ≥ 60 fps (16.6 ms) and p95 ≤ 20 ms. Today: bare grey valley 45 fps avg, p95 31.6 ms at 2560x1510 (owner, renderer not recorded).
**Gate before any look work: brief 1 step 0 measures the bare valley in both renderers with GPU/CPU split. If bare Forward+ base > 6 ms GPU
or the frame is CPU-bound, the AL-5 frame-rate fixes come first and the rows below scale down by the same share.**

| # | Feature (`off=` key) | Budget | Levers, in order |
|---|---|---|---|
| 0 | Base: terrain geometry, sky, creatures, UI, AA (`look=grey`) | ≤ 5.0 (measure) | grass setting 252k -> 150k; terrain LOD thresholds x0.8 (`terrain_chunks.gd:20`); creature LOD; TAA -> FXAA |
| 1 | Sun shadows, 4 splits (`shadows`) | 1.5 | max distance 420 -> 160 -> 100 m; clutter/props not casting; 8k -> 4k atlas; 2 splits |
| 2 | Ground PBR (`ground_pbr`) | 1.5 | detiling 3 -> 1 tap; layers per pixel 5 -> 3; normal maps off beyond 40 m; dual scale off |
| 3 | Grass, 3 species (`grass`) | 1.2 | near radius 44 -> 32 m; species 3 -> 2; density x0.7; backlight off |
| 4 | Trees, bark, far canopy (`trees`) | 1.5 | hi LOD 170 -> 120 m; impostor 330 -> 220 m; bark normal off beyond 30 m |
| 5 | Clutter + props + decals (`clutter`, `props`, `decals`) | 0.8 | props shadows off; clutter 30 -> 20 m; props 100 -> 70 m; decals 420 -> 150 |
| 6 | Water look incl. own SSR (`ssr`, `water`) | 0.4 | SSR off; refraction off; caustics off |
| 7 | SSAO (`ssao`) | 0.5 | half -> quarter resolution; off |
| 8 | SDFGI (`sdfgi`) | 1.5 | cascades 4 -> 3; half-resolution probes; off (sky ambient + SSAO) |
| 9 | Volumetric fog (`vfog`) | 0.6 | length 160 -> 100 m; froxel volume 64 -> 48; off (depth fog only) |
| 10 | Glow + TAA (`glow`) | 0.5 | glow off |
| | **Total** | **14.5** | then FSR 2 at 0.77 render scale (last; owner OK, Q8) |

Headroom 2.1 ms. p95 is mostly CPU and hitches: main thread ≤ 1 ms per frame for scatter apply (one chunk per frame), no generation on the main
thread, shader pipelines warmed on the loading screen. Counts: draw calls ≤ 1,500 high / ≤ 600 light; texture VRAM added ≤ 120 MB high
(8 layers + 2 barks at 2K BC7 ≈ 110 MB) and 0 MB light; repo +38 MB (webp + models).
Light tier (Compatibility, owner with `CPORE_RENDERER=compat`): not slower than today's bare valley; agents: software-GL ratio ≤ 1.10.

## 5. Steps (briefs; one commit-sized step each, Sonnet 5.5 or Codex: terrain is critical code)
| Brief | What | Depends on | Owner checks on the RTX |
|---|---|---|---|
| `docs/briefs/i1-1-tier.md` | measure bare valley; lit switch; `terrain_lit.gdshader` with today's materials; HQ env/light; `godot_albedo` fix; `valley/look` switch; bench tier/look/ablate/GPU ms | `dev/alpha-tools` merged (bench) | both renderers bare grey bench; lit valley vs old look; `--grey` |
| `docs/briefs/i1-2-ground.md` | ground PBR arrays + include; look weights (Star) and `greybox.look.json`; wet banks; caustics; far canopy | I1-1 | eye 0.8 m on meadow, forest floor, pond bank; 150 m aerial |
| `docs/briefs/i1-3-scatter.md` | grass species; clutter; props; decals; contact darkening | I1-2 | eye-level ground reads like the lab; no props on paths; bench |
| `docs/briefs/i1-4-forest-water.md` | bark; forest stands in the valley; LOD/impostor distances; water include in game water; full ablation bench and quality presets | I1-3 | forest edge, pond up close, full bench (AL-5 numbers) |

Out of I1: creature notes of AL-4 (texture, spine beads, walk), stronger visual erosion (Q4 of world-look; separate critical-C step),
other biomes (mesa/canyon round in flight), sim trunks or obstacles for valley trees and logs (Q4/Q5).

## 6. Risks
- Forward+ unseen by agents (no Vulkan ICD): every Forward+ value is retuned by the owner; agents check lit layout with `CPORE_LIT=1` on Compatibility.
- Colour drift between tiers (AgX vs the hero ACES palette): accepted (A161 asks one look per tier, not identical tiers); creatures change in high tier.
- Base frame already over budget: §4 gate.
- Visual-only props and trees in play space: keep-outs plus a height cap; sim obstacles need a separate critical-C task.
- Kit cache and settings key changes (`game.gd:136`): tests that read `greybox/look` updated in the same commit.

## 7. Owner questions (recommended default in bold)
1. The 45 fps / p95 31.6 ms run: which renderer? **Re-measure both in I1-1 step 0** (the F8 note's `render` field or the bench row says it).
2. High-tier tonemapper: **AgX 0.85 as the lab you liked**, ACES kept on the light tier; A/B with `CPORE_HQ_TONEMAP=aces`.
3. SDFGI on high by default: **on if the ablation shows ≤ 1.5 ms, else off** (SSAO + sky ambient).
4. Trees inside the playable valley floor: **no for the alpha**, forest on the ring slopes, crest and channel walls (visual only, out of play);
   a walk-in forest needs sim trunk records (critical C, routes and FL goldens re-checked) later.
5. Logs and big rocks: **visual only, ≤ 0.45 m on walkable ground, keep-outs round marks and routes**; sim obstacles later.
6. Grey switch: **setting `valley/look` (default dressed), `--grey`, console `look grey`**; grey = today's flat grey.
7. Light tier: **gets the valley layout (look-map tint, trees, near props without shadows) but not the PBR arrays**.
8. FSR 2 at 0.77 as the last lever: **allowed only if levers 1-4 of every row miss**.
9. Install `vulkan-swrast` so agents can capture Forward+ stills on the CPU (A161): **yes** (agents still never judge the look).
10. +38 MB repo / ~+40 MB build / +110 MB VRAM high for the 2K sets: **yes**.
