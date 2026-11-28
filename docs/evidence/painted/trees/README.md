# PW-1 painted trees: evidence

Branch `look/painted-1`, brief `docs/briefs/painted-1-trees.md`, plan `docs/plans/painted-world.md` 2, 3, 6, decision A189 (tree style C,
"natural painted"). Rendered on **software GL** (Compatibility, llvmpipe, 960x540, seed 7, the real greybox valley, noon), with the realistic
grass and the grey valley ground untouched. The RTX look (Forward+) is the owner's verdict; nothing here is an RTX number.

## What was built
- `godot/game/island/paint_tree.gd`: the generators of lab style C (`lab/tree-style-approved`, `ts_meshes.gd`) ported without changing a number: P1 pine (fan
  tiers, needle-star cards), B1 broadleaf (7 clumps, leaf-tip cards, soft crown normals), S1 bush; X1 snag added (bare forked trunk, from the plan, not in the lab).
  3 / 3 / 2 / 2 seeded variants. Hi, Mid, Far LODs; textures generated at load (128 px needle star, leaf-tip fan, far silhouettes).
- `godot/game/shaders/paint_foliage.gdshader`: the lab's `ts_foliage` + `ts_lighting` (`natural` branch): three flat bands, rim darkening, scanned bark,
  haze. Kept from the game: `focus_keep()` (see-through near the player) and the night fill, byte for byte from `flora.gdshader`. Added: wind (trunk sway,
  clump bob, card flutter within 30 m, scaled by the grass's `meadowWave` gust), a light level so dusk and night dim the bands (the lab's light was
  normalised and never darkened), sun hue taken relative to noon (so noon is the approved look and dusk goes warm), a dithered Hi/Mid/Far cross-fade where the
  outgoing and incoming meshes are exact complements, and zero-size vertices beyond a LOD's range.
- `godot/game/island/paint_forest.gd`: the forest ring of the greybox valley. Visual only. Plan on a worker thread, one 128 m chunk per frame.
- `godot/game/island/island_props.gd`: the Star massif's `caramillo` (B1), `nieblon` and `madre_de_agua` (B1 scaled), `perlilla` and `trenza_de_ribera` (S1)
  take the painted meshes. The dry shrubs `salvisca` and `suspiro` keep theirs (S2 does not exist yet). Trunk records and camera occluders are unchanged.
- `godot/game/shaders/paint_forest_tops.gdshaderinc`: the far carpet term `forest_tops()`, a named **hook, not wired** (the terrain shaders were not touched).

## Deviations from the brief (owner decisions and findings)
- **Colours:** style C natural palette and scanned bark (A189), not the plan 3.7 painted palette. So the brief's "palette by pixel within dE 8 of plan 3.7" does not apply.
- **Step 1 skipped** (`painted.gdshaderinc`, the `paint_sun/paint_shadow/paint_air` globals): they would repaint the global light and air and change the terrain and creature
  look; the owner kept the realistic ground. Painted light is inside the foliage shader only. No `project.godot` change.
- **`--grey`:** the flag is not in main (it is in `look/i1-1-tier`). The forest is skipped when the settings say `look = grey`, `grey = true` or `paint_trees = false`
  (`island.gd _bare_view()`), so I1-1's switch works unchanged when it merges. The alpha valley itself is the greybox island and is dressed.
- **Zones:** the island data holds binary ISL1 marks, not `greybox.look.json`; keep-outs read the same marks and feature lanes through `greybox_landmarks.gd`.
- **Step 0 (renderer check):** below.

## Step 0: renderer check (`godot/devtools/paint_check/`)
Software GL (Compatibility, 4.7.2.stable):
- `light()` with `ATTENUATION` and `render_mode ambient_light_disabled`: works. The sphere under a shadow-casting sun draws banded colours (10 distinct colours)
  and none of the loud magenta ambient (0 magenta pixels). Also measured: `LIGHT_COLOR / PI` equals colour times energy (energy 0.2 gives 0.2), so the shader's
  `SUN_REF` is `CREATURE_SUN_ENERGY` (4.4).
- Spatial `fog()` with the `FOG` output: **fails in Compatibility** ("Unknown identifier in expression: 'FOG'"). `paint_air()` through `FOG` is not possible on
  the light tier; the brief's fallback (engine depth fog) applies. Not needed here: this work keeps the engine's air.
- Forward+ (RTX) **not verified**: run `godot --path godot --rendering-method forward_plus --rendering-driver vulkan --script res://devtools/paint_check/paint_check.gd` with the owner prefix.

## Fix round (review of the first PW-1 pass)
The first stills compared unlike views (a pine stand on grey, against the lab's 65 m canopy), and the Mid/Far figure was a measurement error. Redone:
- **Same cameras.** `side_by_side_p9_under_pines.jpg` (0.8 m eye, pitch 8, in the ring) and `side_by_side_p10_65m.jpg` (65 m over the ring, pitch -24) against the lab's preset 9 and 10,
  **re-rendered from `lab/tree-style-approved` at style C with grass A** (the owner's pick; the old lab stills had painted grass B): `lab_C_preset09_grassA.jpg`, `lab_C_preset10_grassA.jpg`
  (the lab's own `ts_run.sh`, streamer driven by hand, 960x540, software GL). Game stills: high tier, seed 7, grey valley ground (main).
- **Realistic ground, evidence only:** `side_by_side_p9_i12_ground.jpg` (the 65 m shot on that ground did not finish in 55 minutes of software GL, so only the 0.8 m pair exists) are rendered on a throwaway local branch, `look/painted-1` merged with
  `look/i1-2-ground` (not committed to `look/painted-1`; only `island.gd` and `CREDITS.md` conflicted). The game still lacks the lab's undergrowth and flowers (I1-3).
- **Mix and fill:** the scatter is the lab's: 5.2 m cells, pine or broadleaf by roll (about 1.7 k P1, 2.1 k B1, 1.1 k S1, 75 X1 at seed 7), heights 9-19 m and 9-17 m, crown 0.85-1.25 wide;
  the ring is wider (r 95-178 m at the foot of the wall, 184-262 m on the crest) with fewer clearings. At 65 m the foot of the wall shows patches rather than the lab's unbroken canopy.
- **Bark:** the same Poly Haven maps as the lab, now 1024 px (lab 2048; first pass 512). Trunk mean on the 0.8 m stills was (167,146,94) against the lab's (118-145, 104-125, 86-101): too bright and
  yellow, because the lab's sun was cooler and lower. `BARK_TONE = (0.78, 0.78, 1.0)` in the shader brings it close. The crown palette is the lab's, unchanged. Still different: the game's sun is a fixed 38 degrees at noon, so
  fewer trunk faces take the lit band than in the lab; trunks are 6-sided prisms as in the lab.
- **Mid vs Far at 250 m (fixed, measured properly):** the first figure (dE 61-65) came from background-blended edge pixels. `paint_tree_pop.gd` now measures interior pixels at 1280x720. Before the fix P1 11.2 and B1 4.9;
  now the Far quads take the Mid crowns' width (half widths P1 0.17, B1 0.6) and mean colour (a tone applied after the haze, which dominates dark crowns at range) and the alpha cards sample a sharper mip so the pine's fans keep their
  coverage: **dE 6.9 (P1) and 2.2 (B1)**, under 10. Luminance steps through the fades: Hi to Mid 0.037 / 0.008, Mid to Far 0.045 / 0.013, all under 0.06 (`popping.json`).

## Counts
| Mesh (per variant) | Hi | Mid | Far | Plan 3.5 cap (Hi / Mid) |
|---|---|---|---|---|
| P1 pine | 918 | 152 | 6 | 2400 / 600 |
| B1 broadleaf | 1304 | 380 | 6 | 3000 / 700 |
| S1 bush (one LOD, the lab's 200-triangle mesh) | 200 | - | - | 600 / 150 |
| X1 snag | 36 | - | - | n/a |

Valley, seed 7, **high tier** (`quality=high`, software GL), trees on against trees off; draw calls and primitives include shadow passes and everything else (`metrics_*.json`):
| Spot | Draw calls on / off (trees) | Primitives on / off |
|---|---|---|
| p9, 0.8 m in the ring (final: Mid does not cast) | 3860 / 3550 (**310**) | 8.7 M / 2.7 M |
| p10, 65 m over the ring (measured before the Mid shadow change) | 472 / 79 (393) | 8.3 M / 1.2 M |

Tree draw calls are **310 and 393 or fewer, at or under 400** (the 3550 base at p9 is terrain, grass and flora that were already there). Mid no longer casts shadows (the sun's shadows end at 80 m and Mid starts at 60): that took p9 from 493 to 310.
Primitives: trees add about 6 M at p9 and 7 M at p10, **over the plan's 4 M "in view" estimate** (it counts shadow passes; the lab-like canopy is denser); the RTX bench decides.
Layout, seeds 1 / 7 / 42: 5000-5700 trees in 20 chunks, planned in about 100 ms. **Texture memory added: about 3.1 MB** (two 1024 px bark maps, BPTC with mips 2.8 MB; four generated 128 px RGBA8 textures with mips 0.35 MB), under the 5 MB budget. Repo: about +0.6 MB.

## Tests and gates
`make godot-test`: 2823 checks, 0 failures (new: `test_paint_tree.gd` 93 checks: seeded, triangle caps, unit normals, LOD ranges, shared numbers with `look.gd`
and `land.gdshaderinc` and `flora.gdshader`, Star routes; `test_paint_forest.gd`: seeds 1/7/42, no tree in any keep-out, none on a face over 38 degrees, none in water, pass corridor clear).
`make godot-first-loop-e2e` seeds 1, 7, 42: 20 checks, 0 failures each, exit 0.

## Not verified
- Anything on the RTX or Forward+: look, frame time (`trees` row of the bench, <= 1.3 ms), the `light()` parity check. Software-GL frame ratio against main (<= 1.10) was not measured (the machine ran at load 15-30).
- Dusk and night were not rendered (the light level and night fill are tested for presence, not by eye).
- The Star massif route is covered by a mesh test, not by a render.
- "Hatch camera sight": the needle, the pass and both hollows are kept clear by corridors (test), not checked from the hatch camera by a render.
