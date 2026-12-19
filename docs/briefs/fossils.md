# fossils: better-looking fossil finds (branch art/fossils, trial of Codex gpt-6.3-astra)

Pillar: the world rewards looking (VISION: discovery; parts are found in fossils). Tracker test **FOS-1** (owner compares old and new fossils side by side and picks). Asked by the owner 2026-12-12 as a trial of this model on art. Procedure: `.claude/skills/cpore-assets/SKILL.md` (the five checks apply, adapted to code-built props).

## What exists
`godot/game/stage/part_nodes.gd`, function `_find_marker`: each find on the island is a small marker built from Godot primitives: kind 3 is "a tilted stone slab with a ribbed spiral", other kinds are "a few bones", and the clue `spined_fossil` has its own shape (see `setup`). `godot/game/stage/dig_site.gd` is the dig. They are plain and all look alike.

## What to build
1. A new file `godot/game/stage/fossil_models.gd` that builds the fossil and bone finds in code (ArrayMesh / SurfaceTool / primitives; no external files, no Blender, no downloads). `_find_marker` calls it; change `part_nodes.gd` as little as possible (another branch is editing its input handling: touch only the mesh-building lines).
2. At least five distinct fossils that read at game camera distance (4–8 m, seen from above at about 30°): a coiled shell in a slab, a rib cage half buried, a long spine with vertebrae, a skull with jaw, a clawed limb. Keep the spined fossil recognisable as the one the first quest points at. Which find gets which model must be decided from the find's data (kind, clue, part type) and its id, with no randomness outside the seed, so the same island always shows the same fossils.
3. Look: weathered bone and stone, in the game's muted palette (read `docs/VISION.md` and the look decisions in `docs/DESIGN.md`, area "look"); partly sunk in the ground; slight tilt; reads as old and real, not cartoon. Naturalistic, like the creatures (A24). No emissive glow, no floating parts.
4. Budget per fossil: ≤ 1500 triangles, one material per surface kind (bone, stone), ≤ 3 draw calls, no textures larger than what the file generates in code (prefer vertex colour). Build each mesh once and reuse it.
5. Size: fits the existing footprint (the label sits 1.05 m above; spined fossil tips at 0.9 m). Do not change where finds are, how they are picked up, labels, or any gameplay.

## Evidence
`docs/evidence/look/fossils/` as JPG: one sheet with every old marker beside its new model from four angles, and one shot of each new fossil on the island at game camera distance in day light. Render with software GL only.
Write `docs/briefs/fossils-result.md`: the five checks (turn it around; parts; real output in the island; reopens from files alone; cost: triangles and draw calls per model), suite counts, what you could not verify.

## Checks
`--check-only` on new and changed scripts; `make godot-test`; `make godot-first-quest-e2e` (the spined fossil step must still pass).

## Machine rules (hard)
Work only in `/home/diego/Desarrollo/cpore-wt/fossils`. Read `AGENTS.md` first. Software GL only (`LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a godot … --rendering-driver opengl3`) or `--headless`; every Godot run with `--audio-driver Dummy`, `timeout`, `nice -n 10`. Kill only processes you started, by recorded pid; never `pkill`, `killall`, `kill $(pgrep …)`. No installs, no network downloads, no pushes. Do not edit `art/reference/`. If your sandbox cannot commit, leave the work uncommitted and say so in your last message.
