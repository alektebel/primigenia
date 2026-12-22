# Result: water look (water-look, 2026-12-21/22)

Brief: `docs/briefs/water-look.md`. Branch `art/water` (worktree `cpore-wt/water`), Opus 5.5. Tracker: VAL-2 as named by the coordinator (the valley plan `docs/plans/valley-look.md` files the pond as VAL-4). **Not merged. Nothing changes in the game unless `CPORE_WATER` is set** (default `a` = today's shaders, checked by the test).

## What water the game has (before this branch)
- `godot/game/island/water.gd`: the sea (one 40 km `PlaneMesh` at y = 0, in `build`) and the lakes (quads over every pond cell plus a one-cell ring, `lake_arrays`), both drawn with `godot/game/shaders/water.gdshader`: depth colour over the exact ground, sine normals, a foam band, alpha 0.6–0.96. No refraction, no absorption along the view, no reflection of the banks; in the valley the quads' straight seams show.
- `godot/game/island/rivers.gd` + `godot/game/shaders/river.gdshader`: ribbons on the C river map. The greybox valley has none (river map all zero on seed 1); the Star massif island has them.
- The valley (greybox, seed 1; probe `build/water/probe/valley_water.gd`, not committed): the nest lake at (0, 40) m, about 12 m across, bed 35.9 m, level 44.81 m (a 9 m pit with steep walls), and a shallow marsh (about 0.5 m) around (-85, 70) m. 116 pond cells, 249 lake quads. The sea plane is 40 m below the valley floor.
- The sim knows the water (`cp_stage_water_depth`: deeper than 0.7 m blocks, shallower is wading). Nothing swims or drinks. Untouched here.
- The blob lab: `godot/lab/blobs/view/view3d.gd:110`, a flat translucent blue disc (StandardMaterial3D). Untouched.

## What was built
| File | What |
|---|---|
| `godot/game/shaders/water_real.gdshader` | One shader, three levels by define (B, C, D) plus `WATER_FLOW` for ribbons. Both light paths of the project (engine-lit `LIT_TIER` for Forward+; self-lit `WORLD_LIT`/unshaded for Compatibility), via the existing `WorldLight.shader_for`. |
| `godot/game/island/water_look.gd` | Variant switch (`CPORE_WATER=a|b|c|d`, default a), shader/material builder, the generated textures (tileable wave normal map from seamless simplex fBm; caustics made by refracting light through the same wave field onto a plane, n = 1.33), ripple sources: `WaterLook.add_source(node, strength)`, `remove_source`, `splash(pos, strength)` for any node (the future pond octopus), packed as the 8 nearest to the camera. |
| `godot/game/island/water.gd`, `rivers.gd` | Read the variant; `a` builds exactly the old material. C and D: ripple rings from the island's creatures standing or walking in a lake (`hosts`) and from registered nodes. D also swaps the river ribbons to the flow shader. |
| `godot/devtools/water_ab/` | The A/B scene (`water_ab.tscn`, `water_ab.gd`, `ground_ab.gdshader`, `props_ab.gdshader`), `capture.gd` (page stills, clips, split), `valley_shots.gd` (the real valley pond), `tests/water_variants_test.gd`. |
| `tools/water-ab.sh` | The owner's launcher (Forward+, Vulkan, the NVIDIA GPU, like `tools/look-tuner.sh`). |
| `tools/media/water_page.py` | Builds `build/parts-review/agua/index.html`, encodes the clips, deletes the frames, checks every src, copies evidence stills. |
| `Makefile` | `make water-test`. |

### The variants
- **A** today's `water.gdshader` / `river.gdshader`.
- **B** still pond: Beer–Lambert absorption per channel along the real path through the water (screen depth), extinction = absorption (pure water after Pope & Fry 1997, plus dissolved organics that eat blue: 0.42 / 0.10 / 0.16 per m) + turbidity 0.32 per m; single-scatter body colour (deep-water reflectance ≈ 0.02–0.05); Schlick Fresnel (n = 1.33) to the sky; refraction of the bed (screen offset by the normal, capped by depth, rejected when the refracted sample is in front of the water); two scrolling detail normal layers; a faint broken contact line; sun glint. All optical numbers are STARTING VALUES for the owner's A/B.
- **C** B + wind (gust patches drifting downwind and a capillary layer inside them, key W), caustics on whatever is under the surface (bed, legs: placed by the screen depth, so creatures get them too), ripple rings from up to 8 sources (continuous rings at the deep-water phase speed for k = 9/m, about 1 m/s; splash rings fading in ~3 s), and a short screen-space reflection of the banks and creatures (12 steps + 3 bisection steps).
- **D** C on the pond, plus the flow-mapped stream: two-phase flow (two copies of the wave layer sliding along the ribbon half a cycle apart), speed from the bed drop as in `river.gdshader`, foam streaks stretched along the flow, contact foam at rocks and banks. Laid out like the `rivers.gd` ribbons (UV.x along, UV.y across, COLOR class/drop/drainage), so the island's rivers take it with `CPORE_WATER=d`.

### Forward+ vs Compatibility, and how it is handled
- **Depth texture NDC**: Compatibility's depth is reconstructed with `vec3(uv, z) * 2 - 1`, Forward+ with `vec3(uv * 2 - 1, z)` (`CURRENT_RENDERER` branch). Both reverse-Z; probed on software GL.
- **Screen texture contents**: Forward+ holds linear HDR (used as is, into EMISSION); Compatibility holds the tone-mapped display colour (decoded with `srgb_decode`; the self-lit path then works in display-linear and writes `display_out`, like every world shader). Probed: with absorption and reflection off (`debug_mode 1`) the water shows exactly the scene behind on both paths (test 3).
- **Compatibility + `CPORE_LIT=1`** (layout checks only): re-tone-mapping the screen texture made the bed black, so this path lets the blend show the bed instead (alpha from the transmittance); no refraction or caustics there. Never silently black, never pink (test 2).
- **Lighting**: on Forward+ the engine lights the water body (diffuse albedo = in-scatter, receives the sun's shadows), adds the Fresnel sky reflection from the radiance map and the sun glint (SPECULAR 0.5 → F0 0.04, ROUGHNESS 0.02–0.09); the bed comes in as EMISSION × (1 − F); the SSR hit replaces part of the engine's sky reflection. On Compatibility the shader does it all itself. Shadows on water: a light tint (0.80/0.83/0.88) instead of the ground's, because a shadow on water only removes the in-scattered light and the glint.
- **Not used**: Godot's SSR (it skips transparent surfaces), a planar reflection camera, refraction via `normal_roughness` (Forward+ only), volumetric fog interplay. Everything else exists in both renderers.

### Expected cost (not measurable here; by construction)
Per water pixel: A ≈ sines + 4 height fetches. B: 2 wave taps, 2 depth taps, 1 screen tap, 4 height fetches, ~60 ALU ops. C: B + 1 wave tap, 2 caustic taps, up to 15 depth taps (reflection march), 8 ripple terms. D: C; ribbons 4 wave taps. One transparent pass, no extra cameras, no per-light loops. Draw calls: unchanged (same lake/sea/ribbon meshes, new material). Expected on the RTX: B low, C/D moderate (the reflection march is the cost), only where water covers the screen. The A/B scene prints frame time and GPU time (`RenderingServer.viewport_get_measured_render_time_gpu`), vsync off; key 0 hides the water for the baseline.

## The owner's A/B (their GPU)
`tools/water-ab.sh` (from the repo root). Keys: 1–4 variant A–D (Shift+1–4 the right side), TAB split screen (the divider follows the mouse), T time of day (noon, golden hour, overcast, night with moon), W wind, V next fixed view (shore close-up, across the pond, from above, the stream), R a splash, 0 no water, H help, Esc quit; mouse drag orbits, wheel zooms. In the valley: launch the game with `CPORE_WATER=b` (or c, d).

## Evidence
Page: `build/parts-review/agua/index.html` (not committed; stills, slider compares, clips; every image labelled "render por software"). Stills in `docs/evidence/valley/water/`.

## Numbers
| Check | Result |
|---|---|
| `make water-test` (35 checks: default is A and byte-identical to today's shaders; every variant and stream draws, not black or magenta, in both light paths; `debug_mode 1` = the scene behind, mean diff 0.00 on both paths; bed-to-deep gap) | 0 failures, exit 0 |
| Bed-to-deep luminance gap, A/B pond from above at noon (self-lit) | B 26 %, C 29 % (target ≥ 20 %) |
| Bed-to-deep gap, the REAL valley pond from above at noon (`tools/media/water_gap.py` on the stills) | A 22 % (milky: deep 152), B 47 %, C 50 %, D 50 % |
| `make -o godot godot-test` | 4824 checks, 0 failures, exit 0 |
| `make -o godot godot-play-test` | 251 checks, 0 failures, exit 0 |
| `make -o godot godot-first-quest-e2e` | 27 checks, 0 failures, tick 7398, hash 842cb0e89089d1c4, replay identical |
| first-quest e2e with `CPORE_WATER=c` | same tick and hash (the variant is visual only) |
| Water draw calls | +0 (same meshes, new material) |

Suites ran twice: on 2ffec440 (this branch with the final water.gd, rivers.gd and water_look.gd; later commits add only evidence, page tools and .uid files) and earlier on 392fd51c; all exit 0. `make water-test` reran on the final tree: exit 0.

## Frank lines (software render)
- **A**: a pale-blue plastic sheet: hides the bed, reflects no bank or creature; in the valley the straight seams of the quads show. Only the colour says water.
- **B**: reads as still water: sandy bed visible where it is shallow, dark middle, the sky reflected at grazing angles. Gives itself away by reflecting only the sky (no banks, no creatures) and by being glass-smooth.
- **C**: the most believable: reflects the bank and the creature, legs visible under water with caustics, rings when walking. Gives itself away where the reflection runs out of screen data (edges, behind objects), a sun glint still a little wide in the valley, and the valley's shallow west marsh, which reads as wet sand.
- **D**: the pond is C. The transparent stream with foam moving downstream is more real up close, but from afar it nearly vanishes and does not read as water at a glance (A's pale blue does).

## What could not be verified (everything GPU)
The Forward+ look (engine lighting of the water body, the radiance-map sky reflection and sun glint, TAA with the screen-texture reads, SSAO/fog interplay), frame time and GPU time, and the owner's laptop at full power. The software captures use the self-lit (Compatibility) path, which is exact there (test 3) but is not what the RTX shows. The overcast preset is a stand-in (the game has no overcast). The night look was only glanced at.

## Placing water elsewhere in the valley (not done; needs a decision)
The valley already has water (the nest pit and the west marsh). A natural pond with a shallow shelf for wading, like the A/B scene, would need: a terrain feature in `data/islands/greybox.island.json` (the nest `lake` today is r 6 m, depth 10 m: a gentler profile = a wider radius and a shallower depth, or a new bowl feature in the C island descriptor), which moves the greybox terrain hashes and the first-loop tests (valley flood, nest-to-food paths), so it is a VAL-6-style change with new baselines; the sim's wading rule (0.7 m) already covers a shelf. Rivers in the valley would need `rivers > 0` in the greybox params (also hash-moving). Nothing here touched terrain, sim or greybox data.


## Handoff
- **State**: all work committed on `art/water`. Page `build/parts-review/agua/index.html` (git-ignored, rebuild with `python3 tools/media/water_page.py --notes tools/media/water_notes.json` after `tools/media/water_captures.sh valley_a valley_b valley_c valley_d stills streamstills split clips`, about 1 h 15 min of software rendering).
- **Waiting on the owner**: run `tools/water-ab.sh` on the RTX, pick a variant (and say if the optics need retuning: `absorb`, `turbidity`, `body_gain`, `wave_amp`, `refraction`, wind strength are uniforms in `water_real.gdshader`), read the frame/GPU ms against key 0. Then in the valley: `CPORE_WATER=<pick>`.
- **Next if picked**: make the pick the default (one line in `water_look.gd` `game_variant`), retire the A path later; the tracker row (VAL-2 / VAL-4) gets the owner's mark. The pond octopus (OCT-1) can call `WaterLook.add_source(node)` while swimming and `WaterLook.splash(pos)` when it surfaces; its body darkens with depth automatically (absorption through the screen depth).
- **Known gaps**: the SSR in C stops at the screen edge; the marsh reads as wet sand (it is 0.5 m deep and clear: lower `turbidity` contrast or a darker marsh bed would help); stream foam does not trail downstream of rocks (only contact foam); the blob lab's pond is untouched.
- **Not touched**: core/, terrain and greybox data, pond cells, depth, the sim, hashes.


# Round 2: D as default (A253, 2026-12-22)

The owner picked C ("I like 3") and then D ("I like 4 more"). **D is the default on the engine-lit tier (Forward+)**: ponds and sea look as C, river ribbons use the flow shader. Light tier / Compatibility keeps A (today's water; the test keeps its code byte-identical). `CPORE_WATER=a|b|c|d` overrides. The valley has no rivers, so there D = C.

## Changes
- `water_look.gd` `game_variant()`: D if `RenderTier.lit()`, else A.
- `water_real.gdshader`: sun glitter on a fine capillary normal (also the engine NORMAL on the lit tier; roughness floor 0.02 → 0.03), dimmed by night light; reflection confidence fades over a wider screen edge, with hit thickness and spent steps; streams behave as deeper water and reflect ≥ 28 % sky from 20 m on; a little more bank foam; ponds count at least 0.6 m of optical path once 25 cm deep (wet-sand marsh).
- Creature ripples were already wired through `island.hosts` (`water.gd` `_process`); the test now checks the 8-nearest packing, land and height rejection, and `add_source`.
- New tools: `river_shots.gd`, `wade_shots.gd`, `water_counts.gd`; `valley_shots.gd` takes a night time of day and `CPORE_SHOT_VIEWS`/`CPORE_SHOT_TODS`; `water_page.py` adds the "Elegida: D" section.

## Numbers (software GL)
| Check | Result |
|---|---|
| water-test | 45 checks, 0 failures; bed-to-deep gap B 24 %, C 27 % (target ≥ 20 %) |
| godot-test / play / actions / alpha-release | 4824 / 251 / 555 / 32 checks, 0 failures |
| first-quest e2e | 27 checks, 0 failures, tick 7398, hash 842cb0e89089d1c4 |
| first-loop valley check | 388 checks, 0 failures |
| Draw calls / primitives, A = D | nest 235 / 1368790; pond 322 / 1607392; marsh 178 / 1236462 |

## Seen in software stills (self-lit path, not what the RTX draws)
- Noon: the glint is now small sparkles. Legs, bed and ripple rings show around the wading player.
- Golden hour: dim mauve, not black. A straight darker band crosses the pond; A has the same band in the same place.
- Night: dark, a faint moon glitter, no glow. A (old water, still the light-tier default) stays pale and bright at night.
- Marsh from about 16 m at a grazing angle: still a pale sheet at noon and golden hour (it reflects the pale horizon sky, not the cliff wall behind: the reflection march does not reach). Close up it reads as water.
- Rivers: D reads as water from 170 m (grey-blue, duller than A).
- The wading clip has small square dust puffs (run push-off, `actor_driver.gd` `_dust_kick`), one frame black. Probably not the water; not checked.
- One `water_counts.gd` run hung at start (7 s of CPU in 6 min) under load 50+ and was killed; the rerun was fine.

## Handoff
- **State**: committed on `art/water`; not merged into main. Main (up to COLL-1) is merged into the branch and all the suites above passed again after that merge (same counts, same hash). The `first-loop` map JPGs that a suite rewrites were restored.
- **Not verified**: everything on a GPU (engine lighting, radiance-map sky reflection, glint, TAA, frame time).
- **Waiting on the owner**: see D in the real valley on the RTX. If the marsh still reads as sand there, the next step is the reflected sky near the horizon.
- **Page**: `build/parts-review/agua/index.html` (git-ignored), section "Elegida: D".
