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

## Counts
| Mesh (per variant) | Hi | Mid | Far | Plan 3.5 cap (Hi / Mid) |
|---|---|---|---|---|
| P1 pine | 918 | 152 | 6 | 2400 / 600 |
| B1 broadleaf | 1304 | 380 | 6 | 3000 / 700 |
| S1 bush (one LOD, the lab's 200-triangle mesh) | 200 | - | - | 600 / 150 |
| X1 snag | 36 | - | - | n/a |

Valley, seed 7, **high tier** (forced `quality=high` on software GL; the RTX resolves to the same), trees on against trees off (`metrics_high_trees_*.json`):
| Spot | Draw calls on / off (trees) | Primitives on / off |
|---|---|---|
| eye 0.8 m at the foot of the ring | 342 / 63 (279) | 3.85 M / 0.90 M |
| 30 m from the pine stand | 401 / 80 (321) | 4.35 M / 1.18 M |
| crest shelf | 2754 / 2369 (385) | 4.42 M / 2.44 M |

Tree draw calls are 279 / 321 / 385: **at or under 400** at every spot (the remaining calls are terrain, grass and flora that were already there).
Primitives in the frame include shadow passes and everything else; trees add about 3.0 M at the eye and 30 m, which puts the whole frame at 4.35 M at 30 m, slightly over the
plan's 4 M "in view" estimate (the plan counts triangles in view without shadow passes; not separated here). The light tier (software GL default) has 60 % of the trees,
shorter ranges and fewer calls (eye 212 vs 42 off, crest 1861 vs 1677).
Layout, seeds 1 / 7 / 42: 2600-2900 trees (about 1.5-1.7 k pines, 270-310 broadleaf, 850-940 bushes, 35-49 snags) in 20 chunks, planned in 70-180 ms.
**Texture memory added: about 1.05 MB** (two 512 px bark maps, BPTC with mips 0.7 MB; four generated 128 px RGBA8 textures with mips 0.35 MB), under the 5 MB budget. Repo: +170 KB (two WebP bark maps).

## Popping (`game/tests/paint_tree_pop.gd`, `popping.json`)
One tree on a flat background, 1 m dolly steps, mean luminance of the tree pixels, minus the same dolly with one LOD and no fade:
| | Hi to Mid (56-74 m) | Mid to Far (236-264 m) |
|---|---|---|
| P1 | 0.024 | 0.051 |
| B1 | 0.005 | 0.017 |
All under the 0.06 gate. **Not met: Mid vs Far mean colour at 250 m, dE < 3.** Measured dE 65 (P1) and 61 (B1): the Far crossed quads are wider and brighter than the
thin Mid crowns at that range (the 128 px leaf cards also thin out under mip-mapping, so the pine Mid reads as a sliver at 250 m; see `pop_P1_far250.jpg`). That is how the approved lab's
meshes behave; closing it needs a retuned far silhouette and a coverage-preserving card alpha, which I did not take without the owner seeing the look first.

## Stills (`side_by_side_*.jpg`, `game_*.jpg`)
Left the game, right the lab at style C, `docs/evidence/tree-style/C_preset09.jpg` and `C_preset10.jpg` of `lab/tree-style-approved` (rendered by the lab's own capture,
software GL 960x540, streamer driven by hand). The lab has no crest preset, so both the 30 m and the crest stills are paired with its preset 10 (65 m valley forest view).
- `eye`: 0.8 m at the foot of the densest pine stand. `m30`: 30 m from it. `crest`: on the crest shelf looking into the valley (the framing stands among crest trunks; a cleaner crest view is a follow-up).
- The game's ground is the grey valley (I1-2 is the realistic ground elsewhere), so the trees are judged against grey. Bark is paler orange than the lab's in the sun; the lab had a neutral sun.
- `baseline_no_trees_crest.jpg`: the same spot with `paint_trees = false`.

## Tests and gates
`make godot-test`: 2823 checks, 0 failures (new: `test_paint_tree.gd` 93 checks: seeded, triangle caps, unit normals, LOD ranges, shared numbers with `look.gd`
and `land.gdshaderinc` and `flora.gdshader`, Star routes; `test_paint_forest.gd`: seeds 1/7/42, no tree in any keep-out, none on a face over 38 degrees, none in water, pass corridor clear).
`make godot-first-loop-e2e` seeds 1, 7, 42: 20 checks, 0 failures each, exit 0.

## Not verified
- Anything on the RTX or Forward+: look, frame time (`trees` row of the bench, <= 1.3 ms), the `light()` parity check. Software-GL frame ratio against main (<= 1.10) was not measured (the machine ran at load 15-30).
- Mid vs Far colour match (dE 3) and the quality of the crest still (above). Dusk and night were not rendered (the light level and night fill are tested for presence, not by eye).
- The Star massif route is covered by a mesh test, not by a render.
- "Hatch camera sight": the needle, the pass and both hollows are kept clear by corridors (test), not checked from the hatch camera by a render.
