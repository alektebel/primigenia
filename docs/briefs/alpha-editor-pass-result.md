# ALPHA-4 editor pass: result

## Handoff (kept current)
- Order: 1, 3, 2, 5, 4. Worktree `/home/diego/Desarrollo/cpore-wt/alpha-editor-pass`, branch `game/alpha-editor-pass`.
- Build: `make godot` already run in this worktree (godot/bin, godot/.godot exist, untracked).
- Evidence script: `godot/studio/tests/editor_pass_evidence.gd -- <out> <tag>` (see header for the xvfb command). Checks: `godot/studio/tests/test_editor_pass.gd` (wired into `make godot-studio-test`).
- Items 1 and 3 DONE (see below). Items 2, 5, 4: not started.

## 1. Spine as one body line
- `creature_view_real.gd`: `spine_curve()` (Catmull-Rom through every node, node k is sample k*TUBE_STEPS exactly), `spine_tube_mesh()` (one 10-sided tapered tube), cylinders removed; node pips 11 px -> 6 px radius (picking unchanged, it does not use SPHERE_PX).
- Stills (same camera, seed Merodeador): `docs/evidence/alpha/editor/spine-hover-{before,after}.jpg`, `spine-node-hot-{before,after}.jpg`. After is clearly better: one smooth yellow line with small pips instead of big balls joined by straight sticks. The seed's spine is only gently curved, so the curve is subtle on it.
- Checks: 38 in `test_editor_pass.gd` (curve through all nodes, rings centred on nodes, still true after moving a node and rebuilding, pips small).

## 3. Category bar that can be read
- `studio.gd`: each tab is now glyph (22 px) + name (14 px, ES/EN) in a 124 px bar, selected tab amber-bordered; was 38 px circles with a tiny part thumbnail. Glyphs from `godot/ui/glyphs`: existing `bite`, `observe`, `dig`, plus six new ones drawn here in the same stroke language (`cat_legs`, `cat_arms`, `cat_weapons`, `cat_wings`, `cat_fins`, `cat_details`, with `.import` files). They are NOT in `Glyphs.NAMES` (the UI test pins that at 35) and NOT yet in `docs/godot/ui-mockups/kit.js`; add them there if the glyph sheet should stay the source.
- A line under the category title says "N piezas / parts" and, when parts are not yet owned, "Quedan N por descubrir: gánalas en peleas, hazte amigo de criaturas o busca huesos y fósiles" (the sources in DESIGN G37/A25). Empty categories say so and their tab dims. In the nest, locked parts are hidden, so the count follows what the nest has discovered.
- Collapsed card is only as tall as the list (to keep the closed HUD under 15 percent at 1024x600).
- Stills: `category-bar-closed-{before,after}.jpg`, `category-bar-open-{before,after}.jpg`, `category-wings-{before,after}.jpg`. After is clearly more readable. The weapons and wings glyphs are both leaf-like at 22 px; names disambiguate them.
- Existing assertion changed: `test_interaction.gd` "parts collapse back to an icon strip (<= 64 px)" is now "category bar (<= 150 px)".
- Checks: `test_editor_pass.gd` (every category has a name, glyph, >= 14 px text in ES and EN; the count line for empty, one-part and partial categories).
