# Brief painted-1: the painted light and painted trees in the alpha valley (PW-1, AL-4)

**Tracker:** PW-1 "Painted trees in the valley" (new row, plan §8) and AL-4. Pillar 5 (and 4: sight lines kept).
Plan: `docs/plans/painted-world.md` §2 (light), §3 (trees), §6 rows 1 and 4. Decision A180.
**Where:** branch `look/painted-1-trees` from `claude/v0.1-restore`, worktree `/home/diego/Desarrollo/cpore-wt/painted-1-trees`. Sonnet 5.5 or Codex.
Does not need I1-1 (trees are already engine-lit through `flora.gdshader`). Start when the owner has seen lab B (`lab/tree-style`, WL-T1):
port its generator and fix the six gaps of plan §3.6.
**Pass if:** on the RTX the valley's forest ring reads like the reel's trees at the 0.8 m eye, at 30 m and from the crest; walking in and out
shows no popping; the `trees` row of the bench is ≤ 1.3 ms GPU; tree draw calls ≤ 400; nothing stands in a keep-out.

## Steps (one commit each)
0. **Renderer check (both renderers on 4.7, 5-line test shaders in `godot/devtools/`):** a custom `light()` with `ATTENUATION` and
   `render_mode ambient_light_disabled` gives the same picture in Forward+ (owner's command at the end) and Compatibility (software GL);
   the `FOG` fragment output works in both. Write the result in the evidence README. If `FOG` fails in Compatibility, `paint_air()` falls back to the
   engine's depth fog with `fog_aerial_perspective` (colour from the `paint_air` global each frame).
1. **`godot/game/shaders/painted.gdshaderinc`:** `paint_light(N, L, V, attenuation, wrap, softness, rim)` exactly as plan §2 (t1 0.42, t2 0.74,
   shadow edge `smoothstep(0.35, 0.65, ATTENUATION)`), `paint_air()`, globals `paint_sun`, `paint_shadow`, `paint_air`, `paint_air_density`
   registered in `project.godot` and driven by `godot/game/island/day_night.gd` (midday starting values of plan §2; dusk and night scale with the existing
   `sun_color` / `ambient_color`). A test compares the constants with `look.gd`, as the existing look test does.
2. **`godot/game/island/paint_tree.gd`:** seeded generators for archetypes **P1 tall pine, B1 round broadleaf, S1 bush, X1 snag** (plan §3.1, §3.2):
   trunk rods with root flare, clumps = solid core + leaf cards, **soft crown normals** (`mix(v - clump, v - crown, 0.75)`), per-clump tone step and per-vertex
   clump phase in `COLOR`, 3 shape variants per archetype, LODs Hi / Mid with the triangle caps of plan §3.5. Leaf-cluster atlas (broadleaf scallop, pine fan;
   1024², R coverage, G inner stroke) and far-silhouette atlas (256² per archetype, 3 tones) drawn into `Image`s at load; cache them with the kit cache.
3. **`godot/game/shaders/paint_foliage.gdshader`:** foliage and bark in one shader (UV2 selects, as `flora.gdshader`); palettes of plan §3.7 as uniforms per
   archetype; `paint_light` rows "Foliage" and "Trunks"; under-crown shade; two-tone bark with strokes; base darkening 0.4 m; **keep `focus_keep()`
   (see-through foliage near the player) and the night fill byte for byte**; dithered LOD cross-fade; alpha to coverage, alpha scissor when MSAA is off.
4. **Wind:** trunk sway, clump bob, card flutter within 30 m, scaled by the grass's `meadowWave` gust front (plan §3.4). No animation cost on the CPU.
5. **Placement in the valley:** `godot/game/data/looks/greybox.look.json` with the **forest zones and keep-outs only** (ring slopes ±30 m around r 210 m, crest
   shelf, channel walls; keep-outs: nest r 15 m, every mark of `data/islands/greybox.island.json` r 12 m, channel centre lines ±4 m, pass guard r 20 m; I1 §2.6).
   `godot/game/island/paint_forest.gd`: chunked MultiMeshes (128 m chunks, one per archetype variant per LOD), density P1 1 per 40 m², B1 1 per 120 m² at
   the forest edge, S1 1 per 60 m², X1 2 % of trees; generation on `WorkerThreadPool`, one chunk applied per frame. Visual only: no colliders, not saved,
   hidden in `--grey`. Star massif: the `tree` and `shrub` forms of `flora_mesh.gd:345` route to `paint_tree.gd` (`caramillo` → B1; `nieblon` and
   `madre_de_agua` keep their trunk records and take B1 scaled until J1 / B2 exist); other forms untouched.
6. **Far LOD and carpet:** crossed quads 240-900 m from the far atlas with sphere normals; beyond 800 m a `forest_tops()` term (albedo and normal only)
   for the terrain shader, wired to the forest weight when `terrain_lit` exists (leave a clearly named hook if I1-1 is not merged yet).
7. **Evidence:** stills (software GL, JPG, `docs/evidence/painted/trees/`) at eye 0.8 m under pines, 30 m, crest view, and beside the reel frames
   (reference crops stay local, never committed); counts table; README with what is not verified.

## Checks (numbers the agent reports)
- Triangles per archetype and LOD within plan §3.5; tree draw calls ≤ 400 at every bench spot; added texture memory ≤ 5 MB.
- **Palette by pixel:** sampled patches (sun crown, mid, shade, trunk lit, trunk shade) of the midday stills within ΔE ≤ 8 of the P1 and B1 rows of plan §3.7.
- Popping dolly through 60-70 m and 240-260 m: max per-frame luminance change < 0.06; Mid vs Far mean colour at 250 m ΔE < 3.
- A test: no tree inside any keep-out, seeds 1 / 7 / 42; the FL1 framing test green; the far needle and both hollow markers unoccluded from the hatch camera.
- `make godot-test` and the `first_loop` e2e green; software-GL frame ratio ≤ 1.10 against main at the bench spots.

## What the owner checks on the RTX
`make godot`, walk nest → ring forest → crest at midday and dusk: crowns in three tones with teal shade, red-brown trunks, the gust crossing the crowns,
no popping, the needle and the pass still visible from the nest. Then `make bench BENCH_TIER=high BENCH_ABLATE=1` (once I1-1's bench is merged): the `trees` row.

## Rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only`
first for new scripts. No GPU flags, no installs, no pushes. Kill only pids you recorded; never `pkill`/`killall`. Do not change `core/`,
trunk records, island descs, event ids or snapshots. Nothing from `cpore-refs` into git. Commit WIP before stopping (Codex: leave it uncommitted and say so).

## Owner try (RTX)
Branch `look/painted-1`, worktree `/home/diego/Desarrollo/cpore-wt/painted-1`. Trees are style C, "natural painted" (A189), ported from `lab/tree-style-approved`.

```
__NV_PRIME_RENDER_OFFLOAD=1 __GLX_VENDOR_LIBRARY_NAME=nvidia __VK_LAYER_NV_optimus=NVIDIA_only setsid godot --path /home/diego/Desarrollo/cpore-wt/painted-1/godot --rendering-method forward_plus --rendering-driver vulkan
```
That opens the alpha valley (the greybox island) with the painted forest ring. No extra flag is needed. To compare without trees: the bare playability view is the `--grey` switch of `look/i1-1-tier` (not in this branch yet; the forest already honours
settings `look = grey` / `grey = true`). In this branch alone, set `paint_trees = false` in the game settings.
To check the Star massif trees instead, start the legacy Star island (settings `first_loop` off, `island = star`).

What to look for:
1. Walk from the nest to the foot of the cliff wall (r 120-178 m) and into the pines at eye height: pine tiers in flat value masses, bark in natural colour, the crowns the same as the style C of the lab you approved ("natural painted", not saturated).
2. From 30 m away and from the crest shelf (climb the goat path): a ring of forest around the valley, broadleaf clumps where it thins, bushes under it, a few bare snags. Clearings are on purpose.
3. Walk in and out of the forest: no popping at 60-70 m and 240-260 m (the LOD changes by a dither, not a jump); the wind sways the trunks and bobs the clumps, stronger when the grass wave passes.
4. The creature behind a trunk: the foliage between the camera and the creature dithers see-through, as before.
5. The needle and the pass (north) and both hollows stay visible from the nest; no tree on the paths or marks.
6. Dusk and night: crowns darken with the sun, with the night fill kept.
7. The grass, ground and sky are unchanged (realistic): only trees changed.
Frame time: `make bench BENCH_TIER=high BENCH_ABLATE=1` once the I1-1 bench is merged; the `trees` row should be at or under 1.3 ms.
