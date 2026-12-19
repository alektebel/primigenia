# Part C result (look/alpha-fix-night)

## Handoff
**Done and tested (commit "Bushes no longer float")**
- Item 2, bushes float. Cause VERIFIED: the S1 bush mesh's lowest vertex is 0.1795 / 0.1988 mesh units above its origin, and `PaintForest.plan` scaled it by sy (3-7) without allowing for that. That left 0.5-1.4 m of air under each bush. Fix in `godot/game/island/paint_forest.gd`: constants `S1_BOTTOM`, `S1_HALF`, `BUSH_RING`; the bush is lowered by `S1_BOTTOM*sy` onto the lowest ground under its crown, then sunk 0.1 m.
- Check in `godot/game/tests/test_paint_forest.gd` (seeds 1/7/42): the lowest vertex of every painted tree, bush and snag must be at most 0.25 m over the ground under its origin, and bush crowns at most 0.3 m over their footprint. A further check pins `S1_BOTTOM` to the real mesh aabb.
- Before / after on seed 1: S1 float 1.23 m -> -0.10 m; S1 crown 2.85 m -> -0.10 m. Seeds 7 and 42 were 1.24 / 2.60 and 1.24 / 2.57 before. Trees were already fine (-0.10 m).
- `-- only=test_paint_forest`: 47 checks, 0 failures. The six bush checks failed before the fix.
- Not ported: look/fix-1128's `tree_ground` shader. It fixes trees beyond 78 m, where the terrain LOD lies below the fine ground. That is a different cause from this note, which was taken from 6 m.

**Not done**
- Item 1, night too dark: no code change yet.
- `make godot-test` (full suite) has not been run after the bush change.
- Item 3 (grass report) has not been written.
- No evidence stills yet.

**Item 1 findings so far (inferred, not yet rendered)**
- The ground is pure black (0,0,0) in the note's screenshot, while the foliage is lit by an emission of `ambient_color*24`.
- The owner runs the engine-lit tier (forward_plus), so the terrain is lit only by the moon and by sky ambient. See `day_night.gd` `update_now`, lit branch.
- Moon energy is `HQ_SUN_ENERGY*0.12`, in the colour `MOON`.
- Ambient is `SOURCE_SKY` at contribution 0.85 with energy 0.65, and the painted night sky is very dark (zenith 0.035).
- Terrain shaders get no night fill in the lit branch. Foliage does, through emission.
- My rough estimate gave a non-zero value, so something else may also be crushing it (shadow, AgX toe or fog). It needs a render to confirm.

**Next step**
1. Render night with `CPORE_LIT=1`, software GL. This is the Compatibility renderer pretending to be lit, so it checks layout, not colour:
   `CPORE_LIT=1 LOOK_TODS=midday,night LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path godot --script res://game/tests/look_score_world.gd -- <out> medium`
   It takes more than 10 min, so run it in the background and record the pid.
2. In the lit branch of `day_night.gd`, raise the night fill: for example `ambient_light_sky_contribution` lerped down and `ambient_light_color = NIGHT_AMBIENT` at night, and a higher moon energy (0.12 -> about 0.3). Keep night darker and bluer than day.
3. Add a numeric test: ground albedo about 0.12 * (moon + ambient) * exposure, at midnight, must be above black and below midday, with blue greater than red.
4. Save JPG stills under `docs/evidence/alpha/`, run `make godot-test`, and write the grass report (item 3).
