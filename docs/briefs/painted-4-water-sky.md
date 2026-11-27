# Brief painted-4: painted water, sky and air, screen settings, the full bench (PW-4, AL-4, AL-5)

**Tracker:** PW-4 "Painted water, sky and air; frame rate" (new row, plan §8), AL-4 and AL-5. Pillar 5 (and 4: distance planes).
Plan: `docs/plans/painted-world.md` §2 (air, screen), §4.4, §4.5, §6. Replaces the water half of I1-4 and its closing bench.
**Where:** branch `look/painted-4-water` from main after painted-3 is merged, worktree `/home/diego/Desarrollo/cpore-wt/painted-4-water`. Sonnet 5.5 or Codex.
**Pass if:** on the RTX the pond is good to look at from 0.8 m (the owner disliked the water up close before, A171): clear shallows with the bed visible,
a living shore line, ripple cells, rings round the creature; distance planes separate by colour; the full bench gives ≥ 60 fps avg and p95 ≤ 20 ms at 1440p
in the dressed valley, `water` ≤ 0.25 ms.

## Steps (one commit each)
1. **`godot/game/shaders/paint_water.gdshaderinc`** with `paint_water(depth, xz, flow_dir, flow_speed, view, ...)`, used by lit variants of `water.gdshader`
   and `river.gdshader` (depth from `ground_tri()`, flow from the ribbon tangent, lakes speed 0): three soft depth steps (valley: clear `#BDEFE3` alpha 0.35 to
   0.3 m, turquoise `#4FC4C9` to 1.5 m, deep `#1F7FA6`), Fresnel to the sky gradient, sun sparkles as thresholded shapes clamped 0.9, the dark bank
   reflection within 2-6 m of forest or cliff (look weights). No screen-space trace, no refraction texture.
2. **Shore:** hard white line 4-6 cm at the waterline with a noise wobble, a second thinner line 12-20 cm out breathing every 3 s; fade into the bank as today's
   `shore` varying so lake quads never show an edge; the wet band comes from painted-3.
3. **Ripple cells:** two cellular layers drifting against each other; lines bright on the bed to 1.5 m depth (drawn in the terrain shader from `level_tex`,
   the hook I1 called `fr_bed_caustics`) and as thin light strokes on the surface. Detail fades by `fwidth` beyond 60 m (no moire on far water).
4. **Life:** rings round creatures in the water (the occluder array `occ[12]` passed to the water material), drop rings under tree zones, lily pads
   and reeds as painted cards at the pond edge (≤ 40 instances, keep-outs respected, hidden in `--grey`), 6-10 drifting leaves.
5. **Streams and drops:** flow strokes along the tangent, white strokes and a foam fan at each drop of the spring's stream.
6. **Sky and air:** clouds thresholded to two tones with flat bases (`clouds.gdshaderinc` on the painted path); the meadow's drifting dark patches take the
   cloud layer's speed and direction; `paint_air` valley values (start 60 m, density x 1.6, `#BFE6F2`, sunward `#FFE2B0`) applied to terrain, grass, trees,
   water, props and creatures; dawn, dusk and night values of `paint_sun` / `paint_shadow` in `day_night.gd`.
7. **Screen:** painted-path environment in `RenderTier.apply_environment`: tonemap Linear exposure 1.0 (`CPORE_TONEMAP=agx|aces|linear` to compare),
   MSAA 2x (`CPORE_AA=fxaa`), glow 0.15, SSAO low behind a key (F6 in dev builds), SDFGI, SSIL and volumetric fog off.
8. **Bench and presets:** ablation keys `shadows, ground, grass, trees, props, water, ssao, air, aa, glow`; quality presets high / light with the levers of plan
   §6 in order; the results table in `docs/evidence/painted/bench.md` (owner's run pasted there).

## Checks
- Palette by pixel on the pond still (shallow, mid, deep, shore line) within ΔE ≤ 8; plane separation: a grey card colour at 300 m / 1 km keeps 60 % / 30 % (±8) of its own colour.
- No water drawn over land (the existing `depth < -0.06` discard kept); no square lake-quad edge at any of 8 azimuths round the pond.
- Needle and hollow markers ≥ 0.18 luminance contrast against the sky from the hatch camera at midday, dawn and dusk.
- Draw calls ≤ 900 high / ≤ 450 light at every bench spot; added VRAM for the whole painted set ≤ 6 MB.
- Software-GL frame ratio ≤ 1.10; `make godot-test`, `first_loop` e2e green; a day-cycle sweep (8 hours sampled) with no clipped white (max channel ≤ 0.98 outside sparkles).

## What the owner checks on the RTX
1. Pond at 0.8 m, standing in it and from the bank, at midday and dusk; the spring's stream and its drops.
2. From the crest: far ring forest, cliffs and the needle in separate colour planes.
3. `make bench BENCH_TIER=high BENCH_ABLATE=1` and `BENCH_TIER=light`: paste both tables (AL-5).
4. A/B: `CPORE_TONEMAP=agx`, `CPORE_AA=fxaa`, SSAO key (plan Q2, Q3, Q7).

## Rules
As painted-1. The hydrology (where water is) is not touched; no change to `core/` or descs.
