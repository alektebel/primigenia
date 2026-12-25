# Scenery from the downloads: the trees, the crag and the rocks go into the game

Tracker test: AL-25. Decisions: A275.1 (the owner's yes, D-57), A273.2 (licences), A189.2 (grass and ground stay), A274 (the trailer shows the game). Pillars 5 (the look) and 4 (exploration pulls: the crag and the landmark trees are things to walk towards), `docs/VISION.md`.

**Not to launch before package 8.** Branch `art/scenery-downloads`, worktree `/home/diego/Desarrollo/cpore-wt/scenery`, from the alpha candidate as it stands after package 8.

## Why

The owner approved a trailer storyboard that shows the valley with trees, a crag and rocks they downloaded, and then said yes to putting them into the game ("and yes", confirmed as yes to this). The trailer's own test says everything in it must be in the alpha people then play, so the film waits for this task.

## The files

They stay where the owner keeps them, outside the repo; `godot/game/tests/trailer_boards.gd` on `ui/cinematics` shows where and how they are read, and `docs/briefs/trailer-look.md` there has the licence of each, read from inside the file. Use only these:

| File | Author | Licence | Triangles | Role |
|---|---|---|---|---|
| low_poly_big_old_tree_3d_model_free | iGauravRajput | CC BY 4.0 | 31,532 | Landmark: the orange tree |
| big_banyan_tree_3d_model_free | iGauravRajput | CC BY 4.0 | 261,687 | Landmark: the tree over the nest |
| peak_cliff_mountain_rock | Metazeon | CC BY 4.0 | 991,160 | The crag beyond the pass |
| lowpoly_rocks_-_free_download | Loïc Norgeot | CC BY 4.0 | 12,599 the set | Rocks |
| gravel_rally_tree_pack_27_trees_3_seasons | deni_spa | CC BY 4.0 | 1,900 to 24,000 a tree | The forest: pines, planes, beeches, hazel, bushes |
| tree_low_poly_lowpoly (two trees) | 00amza | CC BY 4.0 | 816 and 813 | The forest: leafy trees |

Not used: the three rock packs under the Sketchfab Standard licence (never), the stylized grass pack (grass and ground stay as the owner approved them, A189.2).

**Committing game-ready copies waits on the owner (tracker D-60).** The standing rule is that downloaded models are never committed. A game cannot ship files that are not in it, so the reduced and converted copies of these six CC BY files would have to enter the repo with their credits. Until the owner says yes, keep the copies in a folder the branch ignores, and say in the result exactly which files would be committed and how big they are.

## Step 1: the landmarks (do this first, show it, then go on)

1. **Survey before changing anything**, in the result note: how today's trees and rocks are placed and drawn (`paint_forest.gd`, `paint_tree.gd`, `flora_placement.gd`, `valley_props.gd`, `island_props.gd`, `paint_foliage.gdshader`), where their levels of detail, wind, collisions and the leaf fade in front of the camera come from, and whether the C core knows tree trunks and rocks as obstacles (positions and radii).
2. The orange old tree at the two places the storyboard uses it (the song by the pool, the fight); the banyan over the nest; the crag where the plain stone needle stands beyond the pass (the storyboard found the old cone poking through it: remove or hide the cone); the rock set as valley rocks.
3. Lighter copies of the heavy files. STARTING VALUES, checked by the counts in point 7 and by the owner's frame-time test: banyan at most 40,000 triangles near, 10,000 mid, 1,500 far; crag at most 60,000 near (it is only seen from far) and 15,000 beyond that; the orange tree as it is near, 8,000 mid, 1,500 far. Shapes must still read as the same tree from the storyboard's cameras: compare stills.
4. **The game's rules do not change.** No edit to the core, to where things stand, or to what blocks the player: the first-quest golden must not move. Where the core has an obstacle for a trunk or rock, the new shape must fit it (scale the model or choose another); where the core has none, the new thing has none either and must not look like it should (no tree in the middle of a path the player walks through). Say which case each landmark is.
5. Roots on the ground: no trunk floats or is buried (within 5 cm of the ground under it, STARTING VALUE; the storyboard's banyan floats).
6. Leaves in front of the camera must not hide the player's creature (today's fade), and crowns move in the wind like today's trees. Both must work on the owner's renderer (Forward+) and on the agents' (Compatibility).

## Step 2: the forest

7. The 27-tree pack and the two leafy trees replace the painted forest **behind a switch** (`CPORE_FOREST=painted|new`, default `painted` until the owner has compared them on their own machine; AL-25). The pack keeps its colour in the points (COLOR_0, with alpha 0: use the colour, ignore the alpha); in full sun the first try came out neon, so match the valley's light before anything else. The storyboard used these calmer mixes: take them from `trailer_boards.gd`.
8. Cost, as counts and not timings (the machine is shared): triangles and draw calls in view at four fixed viewpoints (nest, herd meadow, raiders' mound, the pass) before and after, for both forests. STARTING VALUES: triangles at most 1.5 times today's, draw calls at most today's plus 20 %. Instancing as today's forest does it. On the light tier (integrated graphics, `ui/alpha-shell`) the far forest uses the lowest level.
9. Whoever removes the painted trees for good does it only after the owner has passed AL-25 on their machine. This task leaves both in.

## Credits

Each of the six authors gets a line in `tools/ship/CREDITS.txt` and in `LICENSE-ART.md`: title, author, link, "CC BY 4.0", and "changed: reduced, recoloured". No file ships without its line.

## Tests

- First-quest golden unmoved; `props-ground`, `heights`, `valley-look check`, `camera`, `play` suites as before the change (same old reds, no new ones).
- New `scenery_test.gd`: every landmark and every forest tree stands on the ground (point 5); every trunk and rock the core blocks is drawn inside its obstacle within 10 cm (STARTING VALUE); the leaf fade starts when a crown is between the camera and the player; with `CPORE_FOREST=painted` the valley is drawn exactly as before (same counts).
- Stills, JPG, in `docs/evidence/scenery/`: the four viewpoints before and after, and the storyboard's own cameras for the orange tree, the banyan and the crag beside the storyboard pictures.

## Rules

One Godot at a time, software GL, `--audio-driver Dummy`, `timeout`, `nice -n 10`, isolated user data; `free -g` before each launch, wait under 4 GB; scratch in `build/`; commit as you go; no downloads beyond the six files; nothing pushed.

## Result

`docs/briefs/scenery-downloads-result.md`: the survey, what was placed where, the counts of point 8, the list of files that would be committed with sizes (D-60), what was not checked (frame time on a real card is the owner's), and a page for the owner with the before and after stills.
