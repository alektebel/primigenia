# Brief I1-1: Forward+ high tier with an engine-lit terrain, the grey switch, the bench split (AL-4, AL-5)

**Tracker:** AL-4 (look in the game; this step makes the engine light the terrain) and AL-5 (frame rate; measures the bare valley). Pillar 5.
Plan: `docs/plans/i1-forward-plus.md` §2.1, §2.2, §2.6, §3, §4 gate.
**Where:** branch `look/i1-1-tier` from `claude/v0.1-restore`, worktree `/home/diego/Desarrollo/cpore-wt/i1-1-tier`. Critical code
(terrain): Sonnet 5.5 or Codex. Start after `dev/alpha-tools` is merged (the bench); if it is not, do steps 1-6 and leave 0 and 7 last.
**Pass if:** the owner on the RTX sees the valley lit by the engine in Forward+ (shadows, sky ambient, SSAO) with no seams, no height change
and colours in the same family as today; the light tier unchanged; `--grey` gives today's grey box; the bench prints GPU/CPU ms per spot in both renderers.

## Steps (one commit each)
0. **Measure the bare valley.** Bench (after merge): add GPU and CPU render ms per frame (`RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)`,
   `viewport_get_measured_render_time_gpu/cpu`), texture VRAM (`RENDERING_INFO_TEXTURE_MEM_USED`) and the renderer to every row. Makefile:
   `BENCH_TIER=high` appends `--rendering-method forward_plus --rendering-driver vulkan`. Agent: smoke only. Owner: `make bench BENCH_TIER=high` and
   `make bench BENCH_TIER=light` at 2560x1440 (§4 gate: if base GPU > 6 ms or CPU-bound, report and stop for a decision).
1. **Renderer test in shaders.** Check that 4.7 defines `CURRENT_RENDERER` / `RENDERER_COMPATIBILITY` (3-line shader, `--check-only` and a
   software-GL run). In `look.gdshaderinc:97` `godot_albedo()` return `lin` unchanged when not Compatibility (fallback: global uniform `cpore_lit`).
   Light tier output must be byte-identical (render test stills diff = 0).
2. **Lit switch.** `RenderTier.lit()` in `godot/creature/render_tier.gd`: `is_hq()` unless `CPORE_LIT=0|1`. Unit test for the decision table.
3. **Split the terrain vertex stage.** Move `terrain_body.gdshaderinc:9-41` (lod uniforms, `vertex()`) into `terrain_vertex.gdshaderinc`; the body
   includes it. No behaviour change (stills diff = 0, `terrain_chunks` tests green).
4. **`terrain_lit.gdshader`.** Default lit mode + `specular_schlick_ggx`, includes `terrain_vertex` + maps/rock includes, no `WORLD_LIT`.
   Fragment: the material weights as in `terrain_body.gdshaderinc:263-300` but each material gives albedo (no `rock_light`/`ph_ramp`/`landRamp`/`SH_K` terms),
   normal `gn + rt.tilt` into `NORMAL` (view space), `ROUGHNESS` 0.85 meadow / 0.75 rock / wetness -0.35, `AO` from cavity. Grey uniform and
   `rock_debug` kept. `terrain_chunks.gd:147` uses it when `RenderTier.lit()`; skirts as today (`cull_disabled` replace).
   Grass, water, river: lit variants by code rewrite like `world_light.gd:17` (drop `ambient_light_disabled, specular_disabled` and `#define WORLD_LIT`,
   write linear colour without `scene_out`) when lit.
5. **High-tier environment and light.** `RenderTier.apply_environment`: values of `fr_env.gd:44-92` (AgX 0.85 white 6, sky ambient 0.85, SSAO 0.8,
   glow 0.3, adjustment 1.06/1.12), exponential depth fog with aerial perspective replacing `aerial()` (fog colour from `fog_color` each frame in
   `day_night.gd`), volumetric fog 0.0022 behind `CPORE_HQ_FOG` (default on), SDFGI behind `CPORE_HQ_SDFGI` (default on), SSIL off, `CPORE_HQ_TONEMAP=aces` A/B.
   `day_night.gd:113-116`: when lit, `HQ_SUN_ENERGY` 1.0 and `HQ_EXPOSURE` 0.85 replace the hero values (constants in `look.gd`). Sun shadows: 4 splits,
   split 1 = 0.048 (0-20 m), max 420 m (`fr_env.gd:30-38`).
6. **Grey switch.** Setting `valley/look` (`dressed` default, `grey`) in `game.gd:21-26`, migration of `greybox/look` (explicit true -> grey),
   `--grey` arg, console `look grey|dressed` (live: terrain `greybox` uniform + hide `ValleyProps`/scatter roots), kit key `game.gd:136-138`, uniform at
   `terrain_chunks.gd:164`, `island.gd:380`. Tests that read the old key updated.
7. **Bench look and ablation hooks.** `BENCH_LOOK=dressed|grey`; `BENCH_ABLATE=1` loops the `off=` keys of plan §4 that exist so far
   (`shadows, ssao, sdfgi, vfog, glow, grass`) through a small `RenderTier.set_feature(key, on)` API that later briefs extend.

## Checks
- `vhash` and the C world hash unchanged (seeds 1, 7, 42, grey box and Star); `first_loop` e2e green in both looks; all suites you touch.
- Software GL stills (JPG, `docs/evidence/i1/step1/`): light tier before/after identical; lit path with `CPORE_LIT=1` on Compatibility (layout only).
- Bench smoke on software GL in both looks.
- Report: what changed per step, the bench smoke rows, open issues. Say plainly that Forward+ was not seen.

## What the owner checks on the RTX
1. `make bench BENCH_TIER=high` and `BENCH_TIER=light` (bare grey, step 0) -> paste the two tables in the tracker.
2. `make godot` then play: the game auto-relaunches into Forward+. Walk nest -> grazer hollow at midday and dusk: terrain lit by the sun, creature and
   tree shadows on it, no seams at chunk edges, no floating feet, haze on the far ridges.
3. `CPORE_RENDERER=compat` run: looks exactly as before.
4. `--grey` and console `look grey`: flat grey box.
5. `CPORE_HQ_TONEMAP=aces` vs default: which reads better (Q2).

## Rules
Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a ... --rendering-driver opengl3`), `--audio-driver Dummy`, `timeout`, `nice -n 10`, `--check-only`
first for new scripts. No GPU flags, no installs, no pushes. Kill only pids you recorded; never `pkill`/`killall`. Do not change `core/`,
`godot/extension/visual_terrain.cpp`, island descs, event ids or snapshots. Commit WIP before stopping (Codex: leave it uncommitted and say so).
