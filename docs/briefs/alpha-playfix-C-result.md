# Part C result (look/alpha-fix-night)

## Results

### Item 2, bushes float (done, verified)
- Cause VERIFIED: the S1 bush mesh's lowest vertex is 0.1795 / 0.1988 mesh units above its origin, and `PaintForest.plan` scaled it by sy (3-7) without allowing for that: 0.5-1.4 m of air under each bush.
- Fix in `godot/game/island/paint_forest.gd` (`S1_BOTTOM`, `S1_HALF`, `BUSH_RING`): the bush is lowered by `S1_BOTTOM*sy` onto the lowest ground under its crown, then sunk 0.1 m.
- Check in `godot/game/tests/test_paint_forest.gd` (seeds 1/7/42): the lowest vertex of every painted tree, bush and snag is at most 0.25 m over the ground under its origin; bush crowns at most 0.3 m over their footprint; `S1_BOTTOM` is pinned to the real mesh aabb. Seed 1 before/after: S1 float 1.23 m -> -0.10 m, crown 2.85 m -> -0.10 m. Six bush checks failed before.
- Not ported: look/fix-1128's `tree_ground` shader (trees beyond 78 m, where the terrain LOD lies below the fine ground; a different cause).

### Item 1, night too dark (fixed by numbers; cause INFERRED, not rendered on Forward+)
Which code path sets the night light, per renderer (`godot/game/island/day_night.gd`, `update_now`):
- **Forward+ / engine-lit tier** (`RenderTier.lit()`; the owner's RTX): the engine lights the terrain (`terrain_lit.gdshader` writes only ALBEDO). Light = moon (`sun.light_energy`) + environment ambient (`RenderTier.apply_world_environment`: `AMBIENT_SOURCE_SKY`, sky contribution 0.85). Trees and bushes have their own emission fill (`ambient_color*24`), so they stayed visible: this matches the screenshot (crowns visible, ground black).
- **Compatibility / self-lit tiers** (software GL, and low tier): `scene_out()` in `look.gdshaderinc` adds `ambient_color` after tone mapping inside the shader, and `day_night.gd` sets `NIGHT_AMBIENT` with energy 1.5. That path was never black; software GL cannot show the bug.

Numbers (flat ground, albedo 0.12, midnight, moon at 37.7 deg, exposure HQ 0.85*0.68; model in `DayNight.lit_ground_linear`, sky share approximated by the palette mid-sky colour):
| | linear RGB | luminance | sRGB before tone map |
|---|---|---|---|
| before (moon 0.12, ambient sky-only energy 0.65) | 0.0067 / 0.0091 / 0.0166 | 0.0091 | 0.094 (24/255) |
| after (moon 0.35, ambient NIGHT_AMBIENT x 0.9, sky share 0 at night) | 0.0259 / 0.0328 / 0.0602 | 0.0333 | 0.201 (51/255) |
| midday | 0.1095 / 0.1251 / 0.1450 | 0.1232 | 0.386 |
The sRGB column is before the tone map. AgX then crushes the darks hard, so I MEASURED the displayed value in a minimal scene (flat ground, albedo 0.12 linear, the same light parameters, AgX, software GL, `CPORE_LIT=1`, flat ground only: no SSAO, fog or sky; the 'before' sky ambient is emulated with the palette mid-sky colour): **before (0, 3, 12) / 255 = near black, which matches the screenshot; after (14, 27, 55) / 255**, dark blue-grey, clearly above black. Night is about 27% of midday luminance in the model. The first sweep that used a wrongly sRGB-interpreted albedo showed (0, 1, 11): caught and redone. On the RTX, SSAO and fog will take a bit more off.
STARTING VALUES for the owner to judge on the RTX: `LIT_MOON_ENERGY` 0.35 (was 0.12), `LIT_NIGHT_AMBIENT_ENERGY` 0.9 (was 0.65), night ambient colour `NIGHT_AMBIENT` (0.28, 0.36, 0.72), no sky share at night (`sky_contribution = 0.85*day`). Day values are unchanged (ambient colour goes to black, sky contribution 0.85, energy 1.0, as before). Compatibility path unchanged.
Check: `godot/game/tests/test_night_light.gd` (registered in `run_m0_tests.gd`): midnight ground luminance >= 0.02 and sRGB >= 0.15, <= 40% of midday, blue >= 1.5 x red, bluer than day, moon off inside the cave. With the old constants it fails 2 of 6 (luminance 0.0091 and sRGB 0.094). It checks the parameters through a model, not a render.

### Item 3, denser grass (report only)
The note (155023): "what if we add more denser grass? would it look better?".
- Now: `settings.grass` = 252000 blades (`game.gd`), of which 52000 far (radius 140 m) and 200000 near (radius 44 m, about 26-33 blades/m2). One MultiMesh, 5 vertices / 3 triangles per blade, so about 0.76 M triangles for all the grass (matches the AL-5 bench: grass off removes about 0.79 M primitives).
- Cost scales linearly with the count (vertex work, overdraw, and the shadow pass on medium/high). Doubling the near count adds about 0.6 M triangles: small for an RTX. I have no RTX frame time. The only numbers in the repo are software-GL (llvmpipe) smoke runs, `docs/evidence/i1/step1/bench-smoke-dressed-ablate.md`: valley-grass 2557 ms vs 1601 ms with `off=grass` per frame, which says nothing about the RTX.
- Cheapest way to look denser without paying everywhere: raise only the near share (or shrink `NEAR_R`), keep `FAR_R` blades as they are. Whether it looks better is for the owner: the number is the `grass` setting, so it can be tried with 400000 before any code change. Not measured by me.

### Suites
- `make godot-test`: 4587 checks, 0 failures (after merging `claude/v0.1-restore`).
- New: `test_night_light` (6 checks), `test_paint_forest` bush checks (47 in that file).
- No existing assertion was changed.

### Night stills
Software GL, `CPORE_LIT=1` (Compatibility pretending to be lit): layout only, NOT colour truth, and not the RTX look. `docs/evidence/alpha/night/before.jpg` and `after.jpg` (the flat-ground scene above), `midday.jpg` (sun only, no sky ambient: a reference, not a day look). The full-island render (`island_path_shots.gd`) timed out at 25 min under load (load average about 20) and gave no still.

### Not verified
- The Forward+ render itself (no GPU allowed); the AgX/SSAO/fog effect on the new numbers; the owner's reading of "clearly above black".
- Grass frame time on the RTX.
